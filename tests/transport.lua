local transport = require('unboundxi_transport');
assert(transport.sha256('abc') == 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
assert(transport.sha256('') == 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
assert(transport.sha256('nonce\n{}') == 'b7b682d27250aedc2511fed3087e1c422cc6787c62369a5b9f4a8b0513525d2d');
local function waiting(write)
    local released = 0;
    local methods = {
        wait = function(_, _, ready)
            if write ~= nil then ready[0] = write; end
            return 0;
        end,
        status = function(_, status) status[0] = 204; return 0; end,
        abort = function() end,
        release = function() released = released + 1; end,
    };
    return { request = { methods = methods }, deadline = transport.now() + 15, statusOnly = true }, function() return released; end;
end
local untouched, untouchedReleased = waiting(nil);
local outcome, text, code = transport.poll(untouched);
assert(outcome == 'complete' and text == '' and code == 204 and untouchedReleased() == 1);
local late, lateReleased = waiting(0);
assert(transport.poll(late) == 'pending' and late.request ~= nil and lateReleased() == 0);
if arg[1] ~= nil then
    local origin = assert(arg[1]:match('^http://127%.0%.0%.1:%d+$'));
    local body = '{"test":"fixture"}';
    local time = transport.now();
    local state = assert(transport.start(origin .. '/smoke', body, 'local-fixture'));
    local result, value, status = transport.poll(state);
    assert(result == 'pending', value);
    assert(transport.now() - time < 0.4);
    repeat result, value, status = transport.poll(state) until result ~= 'pending';
    assert(result == 'complete', value);
    assert(value == body and status == 201);
    for _, expected in ipairs({ 202, 204, 410 }) do
        local check = assert(transport.start(origin .. '/sign-in-status/' .. expected, '{}', nil, true));
        repeat result, value, status = transport.poll(check) until result ~= 'pending';
        assert(result == 'complete', value);
        assert(value == '' and status == expected);
    end
    for _ = 1, 8 do
        local login = assert(transport.start(origin .. '/sign-in-status/204', '{}', nil, true));
        repeat result, value, status = transport.poll(login) until result ~= 'pending';
        assert(result == 'complete' and status == 204);
        local device = assert(transport.start(origin .. '/device', '{}', 'local-fixture'));
        repeat result, value, status = transport.poll(device) until result ~= 'pending';
        assert(result == 'complete', value);
        assert(status == 200 and value == '{"device_code":"fixture","name":"R\195\169sum\195\169"}');
        local preview = assert(transport.start(origin .. '/preview', body, 'local-fixture', true));
        repeat result, value, status = transport.poll(preview) until result ~= 'pending';
        assert(result == 'complete' and status == 204 and value == '');
    end
    local oversized = assert(transport.start(origin .. '/oversized', '{}'));
    repeat result, value = transport.poll(oversized) until result ~= 'pending';
    assert(result == 'error' and value:find('bad answer', 1, true), value);
end
print('Windows transport checks passed.');
