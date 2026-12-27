local flow = {};
flow.__index = flow;

local endpoint = require('unboundxi_endpoint');
local devicePath = '/api/transfer/device';
local previewPath = '/api/transfer/preview';
local loginPath = '/api/addon/login';
local loginStatusPath = '/api/addon/login/status';

local function validToken(value)
    return type(value) == 'string' and #value >= 16 and #value <= 192 and value:match('^[A-Za-z0-9._~-]+$') ~= nil;
end

local function inRange(value, minimum, maximum)
    return type(value) == 'number' and value % 1 == 0 and value >= minimum and value <= maximum;
end

function flow.validateOrigin(value)
    if type(value) ~= 'string' or #value > 240 then return nil; end
    local scheme, authority = value:match('^(https?)://([A-Za-z0-9.:-]+)/?$');
    if scheme == nil then return nil; end
    local host, port = authority:match('^([A-Za-z0-9.-]+):(%d+)$');
    if host == nil then
        if authority:find(':', 1, true) then return nil; end
        host = authority;
    end
    host = host:lower();
    if not host:match('^[a-z0-9][a-z0-9.-]*$') or host:match('[.-]$')
        or host:find('..', 1, true) or port ~= nil and not inRange(tonumber(port), 1, 65535) then return nil; end
    if scheme == 'http' and host ~= '127.0.0.1' and host ~= 'localhost' then return nil; end
    return scheme .. '://' .. host .. (port == nil and '' or ':' .. tostring(tonumber(port)));
end

function flow.new(options)
    return setmetatable({
        transport = options.transport,
        json = options.json,
        origin = flow.validateOrigin(options.origin),
        notify = options.notify,
        complete = options.complete,
        requireVerifiedSource = options.requireVerifiedSource == true,
    }, flow);
end

function flow:finish(message)
    local active = self.active;
    if active ~= nil then
        self.transport.cancel(active.request);
        self.active = nil;
    end
    if message ~= nil then self.notify(message); end
end

function flow:isActive()
    return self.active ~= nil;
end

function flow:request(kind, path, payload, token)
    local succeeded, body = pcall(self.json.encode, payload);
    if not succeeded then return false, 'Could not prepare the upload.'; end
    local onlyStatusMatters = kind == 'login_status' or kind == 'preview';
    local request, errorMessage = self.transport.start(self.active.origin .. path, body, token, onlyStatusMatters);
    if request == nil then return false, errorMessage; end
    self.active.kind = kind;
    self.active.request = request;
    return true;
end

function flow:startDevice()
    local active = self.active;
    active.expiresAt = self.transport.now() + 25;
    active.pollKey = nil;
    local started, errorMessage = self:request('device', devicePath, active.character, self.clientKey);
    if not started then self:finish(); end
    return started, errorMessage;
end

function flow:startLogin()
    self.clientKey = nil;
    self.active.loginStarted = true;
    self.active.expiresAt = self.transport.now() + 25;
    local started, errorMessage = self:request('login', loginPath, {});
    if not started then self:finish(); end
    return started, errorMessage;
end

function flow:begin(snapshot)
    if self.active ~= nil then return false, 'An upload is already running.'; end
    if self.origin == nil then return false, 'The website address is missing.'; end
    local character = {
        source_character = { name = snapshot.source_character.name, id = snapshot.source_character.id },
        preview = true,
    };
    if self.requireVerifiedSource then
        local evidence = snapshot.endpoint;
        if type(evidence) ~= 'table' or evidence.status ~= 'observed' or evidence.kind ~= 'client_zone_address'
            or not endpoint.valid(evidence.ip) then
            return false, 'Could not tell which server you are on.';
        end
        character.endpoint = { status = 'observed', kind = 'client_zone_address', ip = evidence.ip };
    else
        character.source_id = snapshot.source_id;
    end
    local succeeded, encoded = pcall(self.json.encode, snapshot);
    if not succeeded or #encoded > 450000 then return false, 'Your character file is too big to upload.'; end
    self.active = {
        origin = self.origin,
        snapshot = encoded,
        character = character,
    };
    if self.clientKey == nil then return self:startLogin(); end
    return self:startDevice();
end

local function browserUrl(origin, path, url)
    local prefix = origin .. path .. '?request=';
    if type(url) ~= 'string' or url:sub(1, #prefix) ~= prefix then return nil; end
    local key = url:sub(#prefix + 1);
    if #key ~= 43 or not key:match('^[A-Za-z0-9_-]+$') then return nil; end
    return url;
end

function flow:openLogin(response)
    local active = self.active;
    local link = browserUrl(active.origin, '/auth/addon', response.browser_url);
    if not validToken(response.client_key)
        or not inRange(response.expires_in, 15, 900) or not inRange(response.interval, 1, 60)
        or link == nil then
        self:finish('The website sent a bad answer. Try again later.');
        return;
    end
    if not self.transport.openBrowser(link) then
        self:finish('Could not open your browser.');
        return;
    end
    local time = self.transport.now();
    active.pollKey = response.client_key;
    active.interval = response.interval;
    active.expiresAt = time + response.expires_in;
    active.nextPoll = time + active.interval;
end

function flow:loginResponse(status)
    if status == 204 then
        self.clientKey = self.active.pollKey;
        local _, errorMessage = self:startDevice();
        if errorMessage ~= nil then self.notify(errorMessage); end
    elseif status == 202 then
        self.active.nextPoll = self.transport.now() + self.active.interval;
    elseif status == 410 then
        self:finish('Sign-in expired. Type /unbound export to try again.');
    else
        self:finish('Could not confirm sign-in. Type /unbound export to try again.');
    end
end

function flow:stageSnapshot()
    local active = self.active;
    local digest = self.transport.sha256(active.challenge .. '\n' .. active.snapshot);
    if digest == nil then
        self:finish('Windows could not prepare the upload.');
        return false;
    end
    local succeeded, errorMessage = self:request('preview', previewPath, {
        device_code = active.deviceKey,
        snapshot = active.snapshot,
        digest = digest,
        acknowledgement = 'status',
    }, self.clientKey);
    if not succeeded then
        active.kind = 'retry';
        self.notify(errorMessage .. ' Type /unbound export to send it again.');
    end
    return succeeded;
end

function flow:prepareSnapshot(response)
    local active = self.active;
    local link = browserUrl(active.origin, '/import', response.browser_url)
        or browserUrl(active.origin, '/transfer', response.browser_url);
    if link == nil or not validToken(response.device_code) or not validToken(response.challenge)
        or not inRange(response.expires_in, 15, 3600) then
        self:finish('The website sent a bad answer. Try again later.');
        return;
    end
    if self.requireVerifiedSource then
        if type(response.source_id) ~= 'string' or #response.source_id > 64 then
            self:finish('The website sent a bad answer. Try again later.');
            return;
        end
        local snapshot = self.json.decode(active.snapshot);
        snapshot.source_id = response.source_id;
        local succeeded, encoded = pcall(self.json.encode, snapshot);
        if not succeeded or #encoded > 450000 then
            self:finish('Your character file is too big to upload.');
            return;
        end
        active.snapshot = encoded;
        if response.review_only == true then
            self.notify('Staff will review your import before it goes through.');
        end
    end
    active.deviceKey = response.device_code;
    active.challenge = response.challenge;
    active.browserUrl = link;
    active.expiresAt = self.transport.now() + response.expires_in;
    self:stageSnapshot();
end

function flow:canRetry(character)
    local active = self.active;
    return active ~= nil and active.kind == 'retry' and active.character.source_character.id == character;
end

function flow:retry()
    if self.active == nil or self.active.kind ~= 'retry' then
        return false, 'There is no upload to retry.';
    end
    if self.transport.now() >= self.active.expiresAt then
        self:finish();
        return false, 'The upload expired. Type /unbound export to start again.';
    end
    return self:stageSnapshot();
end

function flow:recover(kind, message)
    local active = self.active;
    if kind == 'preview' then
        active.kind = 'retry';
        self.notify(message .. ' Type /unbound export to send it again.');
    elseif kind == 'login_status' then
        active.interval = math.min(60, active.interval + 5);
        active.nextPoll = self.transport.now() + active.interval;
    else
        self:finish(message);
    end
end

function flow:update()
    local active = self.active;
    if active == nil then return; end
    local time = self.transport.now();
    if time >= active.expiresAt then
        self:finish('The upload expired. Type /unbound export to start again.');
        return;
    end
    if active.request == nil then
        if active.pollKey ~= nil and time >= active.nextPoll then
            local started, errorMessage = self:request('login_status', loginStatusPath,
                { client_key = active.pollKey });
            if not started then self:recover('login_status', errorMessage); end
        end
        return;
    end
    local result, body, status = self.transport.poll(active.request);
    if result == 'pending' then return; end
    active.request = nil;
    if result == 'error' then
        self:recover(active.kind, body);
        return;
    end
    if status == 429 or status >= 500 then
        local message = 'The website has a problem (error ' .. tostring(status) .. ').';
        self:recover(active.kind, message);
        return;
    end
    if active.kind == 'login_status' then
        self:loginResponse(status);
        return;
    end
    if status < 200 or status > 299 then
        if status == 403 and active.kind == 'device' and self.requireVerifiedSource then
            self:finish('You cannot import from this server.');
            return;
        end
        if status == 401 and (active.kind == 'device' or active.kind == 'preview') then
            self.clientKey = nil;
            if active.loginStarted then
                self:finish('Sign-in expired. Type /unbound export to try again.');
            else
                local _, errorMessage = self:startLogin();
                if errorMessage ~= nil then self.notify(errorMessage); end
            end
            return;
        end
        self:finish('The website refused the upload (error ' .. tostring(status) .. ').');
        return;
    end
    if active.kind == 'preview' then
        if status ~= 204 then
            self:recover(active.kind, 'The website did not save your character.');
        elseif not self.transport.openBrowser(active.browserUrl) then
            self:finish('Could not open your browser.');
        else
            self:finish('Finish the import in your browser.');
            if self.complete ~= nil then self.complete(); end
        end
        return;
    end
    local succeeded, response = pcall(self.json.decode, body);
    if not succeeded or type(response) ~= 'table' then
        self:finish('The website sent a bad answer. Try again later.');
        return;
    end
    if active.kind == 'login' then
        self:openLogin(response);
    else
        self:prepareSnapshot(response);
    end
end

return flow;
