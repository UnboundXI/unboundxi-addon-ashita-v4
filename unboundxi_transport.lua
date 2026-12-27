local ffi = require('ffi');

ffi.cdef[[
typedef struct ux_guid {
    uint32_t data1;
    uint16_t data2;
    uint16_t data3;
    uint8_t data4[8];
} ux_guid;
typedef struct ux_pair { void* first; void* second; } ux_pair;
typedef struct ux_variant {
    uint16_t kind;
    uint16_t reserved[3];
    union {
        int32_t number;
        int16_t boolean;
        uint16_t* text;
        void* array;
        ux_pair pair;
        double alignment;
    } data;
} ux_variant;
typedef struct ux_request ux_request;
typedef struct ux_requests {
    void* queryInterface;
    void* addRef;
    uint32_t (__stdcall *release)(ux_request*);
    void* typeInfoCount;
    void* typeInfo;
    void* names;
    void* invoke;
    void* proxy;
    void* credentials;
    int32_t (__stdcall *open)(ux_request*, uint16_t*, uint16_t*, ux_variant);
    int32_t (__stdcall *header)(ux_request*, uint16_t*, uint16_t*);
    void* responseHeader;
    void* responseHeaders;
    int32_t (__stdcall *send)(ux_request*, ux_variant);
    int32_t (__stdcall *status)(ux_request*, int32_t*);
    void* statusText;
    int32_t (__stdcall *responseText)(ux_request*, uint16_t**);
    void* body;
    void* responseStream;
    void* getOption;
    int32_t (__stdcall *setOption)(ux_request*, int32_t, ux_variant);
    int32_t (__stdcall *wait)(ux_request*, ux_variant, int16_t*);
    int32_t (__stdcall *abort)(ux_request*);
    int32_t (__stdcall *timeouts)(ux_request*, int32_t, int32_t, int32_t, int32_t);
    void* certificate;
    int32_t (__stdcall *autologon)(ux_request*, int32_t);
} ux_requests;
struct ux_request { const ux_requests* methods; };
int32_t __stdcall CoInitializeEx(void*, uint32_t);
void __stdcall CoUninitialize(void);
int32_t __stdcall CLSIDFromProgID(const uint16_t*, ux_guid*);
int32_t __stdcall CoCreateInstance(const ux_guid*, void*, uint32_t, const ux_guid*, void**);
int32_t __stdcall MultiByteToWideChar(uint32_t, uint32_t, const char*, int32_t, uint16_t*, int32_t);
int32_t __stdcall WideCharToMultiByte(uint32_t, uint32_t, const uint16_t*, int32_t,
    char*, int32_t, const char*, int32_t*);
uint16_t* __stdcall SysAllocStringLen(const uint16_t*, uint32_t);
void __stdcall SysFreeString(uint16_t*);
uint32_t __stdcall SysStringLen(const uint16_t*);
uint64_t __stdcall GetTickCount64(void);
intptr_t __stdcall ShellExecuteW(void*, const uint16_t*, const uint16_t*, const uint16_t*, const uint16_t*, int32_t);
int32_t __stdcall BCryptOpenAlgorithmProvider(void**, const uint16_t*, const uint16_t*, uint32_t);
int32_t __stdcall BCryptHash(void*, uint8_t*, uint32_t, const char*, uint32_t, uint8_t*, uint32_t);
int32_t __stdcall BCryptCloseAlgorithmProvider(void*, uint32_t);
]];

local kernel = ffi.load('kernel32');
local ole = ffi.load('ole32');
local automation = ffi.load('oleaut32');
local bcrypt = ffi.load('bcrypt');
local shell = ffi.load('shell32');
local transport = {};
local responseLimit = 32768;
local bodyLimit = 1048576;
local tokenLimit = 192;
local urlLimit = 512;
local utf8 = 65001;
local rejectInvalidCharacters = 8;
local rejectInvalidWideCharacters = 128;
local variantTypes = { number = 3, text = 8, boolean = 11 };
local requestOptions = { ignoredCertificateErrors = 4, followRedirects = 6 };
local ignoreNoCertificateErrors = 0;
local neverSendWindowsSignIn = 2;
local alreadyInitialized = -2147417850;

local function toWideText(text)
    local count = kernel.MultiByteToWideChar(utf8, rejectInvalidCharacters, text, #text, nil, 0);
    if count == 0 then return nil; end
    local result = ffi.new('uint16_t[?]', count + 1);
    if kernel.MultiByteToWideChar(utf8, rejectInvalidCharacters, text, #text, result, count) ~= count then
        return nil;
    end
    return result, count;
end

local function systemString(text)
    local value, count = toWideText(text);
    if value == nil then return nil; end
    return automation.SysAllocStringLen(value, count);
end

local function setHeader(request, key, value)
    local header, content = systemString(key), systemString(value);
    local result = header ~= nil and content ~= nil and request.methods.header(request, header, content) >= 0;
    automation.SysFreeString(header);
    automation.SysFreeString(content);
    return result;
end

local function number(value)
    local variant = ffi.new('ux_variant');
    variant.kind = variantTypes.number;
    variant.data.number = value;
    return variant;
end

local function boolean(value)
    local variant = ffi.new('ux_variant');
    variant.kind = variantTypes.boolean;
    variant.data.boolean = value and -1 or 0;
    return variant;
end

local function release(state, abort)
    if state.request ~= nil then
        if abort then state.request.methods.abort(state.request); end
        state.request.methods.release(state.request);
        state.request = nil;
    end
    if state.initialized then
        ole.CoUninitialize();
        state.initialized = false;
    end
end

local function responseBody(request)
    local result = ffi.new('uint16_t*[1]');
    if request.methods.responseText(request, result) < 0 then return nil; end
    local count = automation.SysStringLen(result[0]);
    local tooLarge = count > responseLimit;
    local responseText;
    if count == 0 then
        responseText = '';
    elseif not tooLarge then
        local bytes = kernel.WideCharToMultiByte(utf8, rejectInvalidWideCharacters, result[0], count, nil, 0, nil, nil);
        tooLarge = bytes > responseLimit;
        if bytes > 0 and not tooLarge then
            local data = ffi.new('char[?]', bytes);
            if kernel.WideCharToMultiByte(utf8, rejectInvalidWideCharacters, result[0], count,
                data, bytes, nil, nil) == bytes then
                responseText = ffi.string(data, bytes);
            end
        end
    end
    automation.SysFreeString(result[0]);
    return responseText, tooLarge;
end

function transport.now()
    return tonumber(kernel.GetTickCount64()) / 1000;
end

function transport.openBrowser(url)
    local target = toWideText(url);
    if target == nil then return false; end
    return shell.ShellExecuteW(nil, toWideText('open'), target, nil, nil, 1) > 32;
end

function transport.sha256(value)
    local algorithm = ffi.new('void*[1]');
    if bcrypt.BCryptOpenAlgorithmProvider(algorithm, toWideText('SHA256'), nil, 0) < 0 then return nil; end
    local output = ffi.new('uint8_t[32]');
    local status = bcrypt.BCryptHash(algorithm[0], nil, 0, value, #value, output, 32);
    bcrypt.BCryptCloseAlgorithmProvider(algorithm[0], 0);
    if status < 0 then return nil; end
    return (ffi.string(output, 32):gsub('.', function(byte) return ('%02x'):format(byte:byte()); end));
end

function transport.start(url, body, token, statusOnly)
    if type(url) ~= 'string' or #url > urlLimit or type(body) ~= 'string' or #body > bodyLimit
        or token ~= nil and (type(token) ~= 'string' or #token > tokenLimit
            or not token:match('^[A-Za-z0-9._~-]+$')) then
        return nil, 'Could not prepare the upload.';
    end
    local state = { statusOnly = statusOnly };
    local initialize = ole.CoInitializeEx(nil, 2);
    if initialize < 0 and initialize ~= alreadyInitialized then
        return nil, 'Windows could not connect.';
    end
    state.initialized = initialize >= 0;
    local classId = ffi.new('ux_guid[1]');
    local requestId = ffi.new('ux_guid[1]', {
        { 0x016fe2ec, 0xb2c8, 0x45f8, { 0xb2, 0x3b, 0x39, 0xe5, 0x3a, 0x75, 0x39, 0x6b } },
    });
    local target = ffi.new('void*[1]');
    if ole.CLSIDFromProgID(toWideText('WinHttp.WinHttpRequest.5.1'), classId) < 0
        or ole.CoCreateInstance(classId, nil, 1, requestId, target) < 0 then
        release(state);
        return nil, 'Windows could not connect.';
    end
    local request = ffi.cast('ux_request*', target[0]);
    state.request = request;
    local method, address = systemString('POST'), systemString(url);
    local opened = method ~= nil and address ~= nil
        and request.methods.timeouts(request, 3000, 3000, 5000, 8000) >= 0
        and request.methods.open(request, method, address, boolean(true)) >= 0;
    automation.SysFreeString(method);
    automation.SysFreeString(address);
    if not opened
        or request.methods.setOption(request, requestOptions.ignoredCertificateErrors,
            number(ignoreNoCertificateErrors)) < 0
        or request.methods.setOption(request, requestOptions.followRedirects, boolean(false)) < 0
        or request.methods.autologon(request, neverSendWindowsSignIn) < 0
        or not setHeader(request, 'Content-Type', 'application/json')
        or not setHeader(request, 'Accept', 'application/json')
        or token ~= nil and not setHeader(request, 'Authorization', 'Bearer ' .. token) then
        release(state, true);
        return nil, 'Could not make a secure connection.';
    end
    local payload = systemString(body);
    if payload == nil then
        release(state, true);
        return nil, 'Could not prepare the upload.';
    end
    local variant = ffi.new('ux_variant');
    variant.kind = variantTypes.text;
    variant.data.text = payload;
    local sent = request.methods.send(request, variant);
    automation.SysFreeString(payload);
    if sent < 0 then
        release(state, true);
        return nil, 'Could not reach the website.';
    end
    state.deadline = transport.now() + 15;
    return state;
end

function transport.poll(state)
    if state.request == nil then return 'error', 'The connection was closed.'; end
    if transport.now() >= state.deadline then
        release(state, true);
        if state.readingResponse then return 'error', 'Could not read the answer from the website.'; end
        return 'error', 'The website took too long to answer.';
    end
    local request = state.request;
    local ready = ffi.new('int16_t[1]', -1);
    if request.methods.wait(request, number(0), ready) < 0 then
        release(state, true);
        return 'error', 'Could not reach the website.';
    end
    if ready[0] == 0 then return 'pending'; end
    state.readingResponse = true;
    local status = ffi.new('int32_t[1]');
    if request.methods.status(request, status) < 0 or status[0] < 100 or status[0] > 599 then return 'pending'; end
    if state.statusOnly or status[0] < 200 or status[0] >= 300 then
        release(state);
        return 'complete', '', status[0];
    end
    local response, tooLarge = responseBody(request);
    if tooLarge then
        release(state);
        return 'error', 'The website sent a bad answer. Try again later.';
    end
    if response == nil or response == '' then return 'pending'; end
    release(state);
    return 'complete', response, status[0];
end

function transport.cancel(state)
    if state ~= nil then release(state, true); end
end

return transport;
