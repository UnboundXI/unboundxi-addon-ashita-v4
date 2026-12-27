local entry = assert(arg[1], 'Pass the full addon entry point.');
local library = assert(arg[2], 'Pass the Ashita v4 addons/libs directory.');
local directory = entry:match('^(.*)[/\\]') or '.';
package.path = directory .. '/?.lua;' .. library .. '/?.lua;' .. package.path;

local fixture = dofile('tests/pilot-fixture.lua');
local events = {};
local requests = {};
local output = {};
local realPrint = print;
local now = 0;
local memoryReads = 0;
local requireVerifiedSource = arg[3] == 'verified';
local zoneAddress = '203.0.113.17';

package.preload.common = function()
    T = function(value) return value; end;
    string.fmt = string.format;
end;
package.preload.unboundxi_settings = function()
    return { origin = 'http://127.0.0.1:3000', allowCapture = true,
        requireVerifiedSource = requireVerifiedSource, source = 'horizonxi' };
end;
local endpoint = require('unboundxi_endpoint');
endpoint.current = function() return function() return zoneAddress; end; end;
package.preload.unboundxi_transport = function()
    return {
        now = function() return now; end,
        start = function(url, body, authorization)
            assert(authorization == nil);
            requests[#requests + 1] = { url = url, body = body };
            return {};
        end,
        poll = function() return 'pending'; end,
        cancel = function() end,
    };
end;

addon = {};
AshitaCore = {
    GetMemoryManager = function()
        memoryReads = memoryReads + 1;
        return fixture.memory();
    end,
    GetResourceManager = fixture.resources,
};
ashita = {
    events = {
        register = function(kind, _, callback)
            assert(kind == 'load' or kind == 'command' or kind == 'd3d_present' or kind == 'unload' or
                kind == 'packet_in' or kind == 'packet_out', kind);
            events[kind] = callback;
        end,
    },
};
print = function(value) output[#output + 1] = value; end;
local overlay = { objects = {}, destroyed = 0 };
local function screenObject(kind)
    return function(settings)
        settings.kind = kind;
        settings.destroy = function() overlay.destroyed = overlay.destroyed + 1; end;
        overlay.objects[#overlay.objects + 1] = settings;
        return settings;
    end;
end
package.preload.fonts = function() return { new = screenObject('label') }; end;
package.preload.primitives = function() return { new = screenObject('shape') }; end;
local function readOverlay()
    local lines, marks = {}, {};
    overlay.visible = false;
    for _, object in ipairs(overlay.objects) do
        if object.visible and object.kind == 'shape' then
            overlay.visible = true;
            if object.width == 15 then marks[object.position_y - 3] = object.color == 0xFF3DB86B and '[x] ' or '[  ] '; end
        end
    end
    for _, object in ipairs(overlay.objects) do
        if object.visible and object.kind == 'label' then
            lines[#lines + 1] = (marks[object.position_y] or '') .. object.text;
        end
    end
    overlay.text = table.concat(lines, '\n');
end
require('common');
local json = require('json');
local encode, uploaded = json.encode, nil;
json.encode = function(value)
    if type(value) == 'table' and value.fields ~= nil then uploaded = value; end
    return encode(value);
end;
local clock = 1796428800;
os.time = function() return clock; end;

dofile(entry);
assert(addon.name == 'unboundxi' and addon.author == 'UnboundXI');
events.load();
assert(output[1]:find('Follow the checklist on your screen', 1, true));
local function command(text, shouldBlock)
    local words = {};
    for word in text:gmatch('%S+') do words[#words + 1] = word; end
    local event = { command = { args = function() return words; end }, blocked = false };
    events.command(event);
    assert(event.blocked == shouldBlock, text);
end

events.d3d_present();
command('/say fixture', false);
local function incoming(id, payload)
    local event = { id = id, data = string.rep('\0', 4) .. payload, blocked = false, injected = false };
    events.packet_in(event);
    assert(event.blocked == false and event.data == string.rep('\0', 4) .. payload);
end
local function u32(value)
    return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216));
end
local function u16(value)
    return string.char(value % 256, math.floor(value / 256) % 256);
end
local page = string.rep('\0', 28) .. string.char(32) .. string.rep('\0', 99);
local function said(text) return table.concat(output, '\n'):find(text, 1, true) ~= nil; end
local function frame(seconds)
    clock = clock + (seconds or 1);
    now = now + (seconds or 1);
    events.d3d_present();
    readOverlay();
end
local function ticked(label) return overlay.text:find('[x] ' .. (label == 'Quests' and 'Items, quests' or label), 1, true) ~= nil; end
frame();
assert(overlay.visible and overlay.text:find('Next step\nChange zones once.', 1, true));
assert(not ticked('Quests') and not ticked('Outpost') and not ticked('Currencies') and not overlay.text:find('Automaton', 1, true));
output = {};
command('/unbound export', true);
frame(6);
assert(#requests == 0 and said('Not ready yet') and said('Change zones once.'));
command('/unbound export', true);
frame(6);
assert(#requests == 0);
incoming(0x00A, u32(1234567) .. string.rep('\0', 0x21 - 8) .. string.char(132)
    .. string.rep('\0', 0x44 - 0x22) .. string.char(10, 7) .. string.rep('\0', 0x80 - 0x46) .. u32(2));
incoming(0x055, page .. u32(1));
incoming(0x056, string.rep('\0', 8) .. string.char(32) .. string.rep('\0', 23) .. u32(0x98));
incoming(0x056, string.char(2) .. string.rep('\0', 31) .. u32(0x50) .. u32(0));
incoming(0x056, u32(2) .. u32(14) .. u32(65535) .. u32(148) .. u32(11) .. string.rep('\0', 12) .. u32(0xFFFF));
incoming(0x056, string.rep('\0', 16) .. u32(0xBEEF) .. u32(7) .. u32(1) .. u32(0) .. u32(0x80));
incoming(0x056, string.rep('\0', 16) .. string.char(1) .. string.rep('\0', 15) .. u32(0xC0));
incoming(0x056, string.char(33) .. string.rep('\0', 31) .. u32(0xD0));
incoming(0x056, string.char(64) .. string.rep('\0', 31) .. u32(0xD8));
incoming(0x063, u32(0x06) .. string.char(3) .. string.rep('\0', 63));
local function guardEvent(first, zone, event) return u32(0x1100001) .. u32(first) .. u32(2) .. u32(4) .. u32(8) .. u32(0) .. u32(0x202) .. u32(75) .. u32(0x3F40801F) .. u16(5) .. u16(zone) .. u16(event) .. u16(8); end
frame();
assert(not ticked('Quests') and overlay.text:find('Next step\nChange zones once.', 1, true));
incoming(0x01D, u32(0) .. u32(0));
frame();
assert(not ticked('Quests'));
incoming(0x01D, u32(1) .. u32(0));
frame();
assert(ticked('Quests') and not ticked('Outpost') and overlay.text:find('Next step\nTalk to ', 1, true));
incoming(0x034, guardEvent(9, 240, 552));
incoming(0x034, guardEvent(3, 240, 32759));
incoming(0x034, guardEvent(5, 237, 32761));
incoming(0x05E, string.rep('\0', 0x90 - 4) .. u32(950) .. string.rep('\0', 0xB0 - 0x94) .. u32(12345));
incoming(0x08C, u32(1) .. string.char(64, 0, 5, 3));
local function outgoingPosition(heading, injected, blocked)
    local packet = string.rep('\0', 0x14) .. string.char(heading) .. string.rep('\0', 11);
    local event = { id = 0x015, data = packet, injected = injected, blocked = blocked };
    events.packet_out(event);
    assert(event.blocked == blocked and event.data == packet);
end
outgoingPosition(193, false, false);
outgoingPosition(22, true, false);
outgoingPosition(33, false, true);
frame();
assert(ticked('Outpost') and not ticked('Currencies') and overlay.text:find('Next step\nOpen the main menu', 1, true));
output = {};
command('/unbound export', true);
command('/unbound export', true);
frame(6);
assert(#requests == 0 and said('Not ready yet') and said('- Currencies') and not said('- Outpost'));
local function openCurrencies() events.packet_out({ id = 0x10F, data = string.rep('\0', 4), injected = false, blocked = false }); end
openCurrencies();
frame(14);
assert(not ticked('Currencies') and overlay.text:find('Waiting for the server', 1, true));
openCurrencies();
frame(1);
assert(not ticked('Currencies') and overlay.text:find('No answer from the server', 1, true));
frame(100);
command('/unbound export', true);
assert(#requests == 0 and not ticked('Currencies'));
openCurrencies();
frame(14);
command('/unbound export', true);
assert(#requests == 0 and not ticked('Currencies'));
frame(1);
assert(ticked('Currencies (not available on this server)') and overlay.text:find('Ready!\nType /unbound export', 1, true));
outgoingPosition(193, false, false);
command('/unbound export', true);
assert(#requests == 1 and requests[1].url == 'http://127.0.0.1:3000/api/addon/login' and not requests[1].body:find('Wayfarer', 1, true));
frame();
local text = encode(uploaded.fields);
assert(text:find('"id":741', 1, true));
assert(text:find('12345', 1, true));
assert(text:find('950', 1, true));
assert(text:find('"id":"conquest_windurst"', 1, true));
assert(not text:find('"id":"conquest_points"', 1, true));
assert(text:find('"id":64', 1, true));
assert(text:find('"rank":3', 1, true));
assert(text:find('"face":10', 1, true));
assert(text:find('"race":7', 1, true));
assert(text:find('"size":2', 1, true));
assert(text:find('"1":"' .. string.rep('00', 8) .. '20' .. string.rep('00', 23), 1, true));
assert(text:find('"0":"02' .. string.rep('00', 31), 1, true));
assert(text:find('"6":"' .. string.rep('00', 16) .. '"', 1, true));
assert(text:find('"toau":7', 1, true));
assert(text:find('"windurst":14', 1, true));
assert(text:find('"sandoria":"21' .. string.rep('00', 7), 1, true));
assert(text:find('"toau":"40' .. string.rep('00', 7), 1, true));
assert(text:find('"completion_page":"01' .. string.rep('00', 15), 1, true));
assert(text:find('"home_point_teleport_hex":"03' .. string.rep('00', 15), 1, true));
assert(text:find('"conquest_guard_params_hex":{"windurst":"0300000002000000040000000800000000000000020200004b0000001f80403f"}', 1, true));
assert(not text:find('outpost_teleporter', 1, true));
assert(text:find('"name":"Darksteel Axe"', 1, true));
assert(text:find('"item_id":16645', 1, true));
assert(text:find('"sub_level":37', 1, true));
assert(text:find('"y":1.5', 1, true));
assert(text:find('"z":33.75', 1, true));
assert(text:find('"rotation":193', 1, true));
assert(text:find('"mog_house":false', 1, true));
command('/unbound cancel', true);

incoming(0x113, u32(11) .. u32(22) .. u32(884) .. u16(131) .. string.rep('\0', 0xF8 - 0x12));
frame();
assert(ticked('Currencies') and not ticked('Currencies (not') and overlay.text:find('Ready!\nType /unbound export', 1, true));
incoming(0x00A, u32(1234567));
incoming(0x01F, string.rep('\0', 12));
output = {};
command('/unbound export', true);
assert(#requests == 1 and said('Finish zoning'));
frame(9);
command('/unbound export', true);
assert(#requests == 1);
frame(1);
output = {};
command('/unbound export', true);
assert(#requests == 2 and said('Your browser will open in a moment') and not said('Not ready'));
text = encode(uploaded.fields);
assert(text:find('"id":"beastman_seal"', 1, true) and text:find('"amount":131', 1, true) and text:find('"amount":884', 1, true));
output = {};
command('/unbound export', true);
assert(#requests == 2 and said('already running'));
command('/unbound cancel', true);
incoming(0x00A, u32(1234567));
for _ = 1, 6 do
    frame(5);
    incoming(0x01F, string.rep('\0', 12));
end
frame();
assert(ticked('Quests'));

events.packet_out({ id = 0x05B, data = string.rep('\0', 0x14), injected = false, blocked = false });
for _ = 1, 3 do
    openCurrencies();
    frame(20);
end
assert(not ticked('Currencies'));
incoming(0x113, string.rep('\0', 0xF8 - 4));
frame();
assert(ticked('Currencies') and overlay.text:find('Ready!', 1, true));

incoming(0x00A, u32(777777));
incoming(0x01D, u32(1) .. u32(0));
incoming(0x113, string.rep('\0', 0xF8 - 4));
output = {};
command('/unbound export', true);
assert(#requests == 2);
for _, old in ipairs({ 'website http://127.0.0.1:4000', 'submit', 'capture', 'preview', 'transfer', 'login', 'retry', 'clear' }) do
    output = {};
    command('/unbound ' .. old, true);
    frame(6);
    assert(#requests == 2 and said('/unbound export | Bring your character'), old);
end

local memory = fixture.memory({ mainJob = 14, dragoonLevel = 75, puppetmasterLevel = 75, petName = 'Firewing' });
AshitaCore.GetMemoryManager = function() return memory; end;
incoming(0x00A, u32(1234567));
incoming(0x01D, u32(1) .. u32(0));
frame();
assert(ticked('Wyvern name') and overlay.text:find('[  ] Automaton\noptional', 1, true));
incoming(0x055, page .. u32(1));
incoming(0x056, string.char(2) .. string.rep('\0', 31) .. u32(0x50) .. u32(0));
incoming(0x056, u32(2) .. u32(14) .. string.rep('\0', 24) .. u32(0xFFFF));
incoming(0x034, guardEvent(3, 240, 32759));
incoming(0x113, string.rep('\0', 0xF8 - 4));
frame();
assert(overlay.text:find('Ready!\nType /unbound export', 1, true) and overlay.text:find('Optional\nSwitch your main or support job to Puppetmaster', 1, true));
output = {};
command('/unbound export', true);
assert(#requests == 2 and said('- Automaton') and said('again within 60 seconds'));
frame(61);
command('/unbound export', true);
assert(#requests == 2);
command('/unbound export', true);
assert(#requests == 3);
command('/unbound cancel', true);
memory = fixture.memory({ dragoonLevel = 75, puppetmasterLevel = 75 });
frame();
assert(ticked('Wyvern name'));
incoming(0x044, string.char(18, 1, 0, 0, 2, 0x21, 1) .. string.rep('\0', 13) .. string.char(6, 0, 0, 0, 3, 0, 0, 0)
    .. string.rep('\0', 24) .. string.char(2) .. string.rep('\0', 31) .. 'Luron' .. string.rep('\0', 11));
frame();
assert(ticked('Automaton'));

local beforeZoning = overlay.text;
local requestsBeforeZoning = #requests;
local loadedMemory = memory;
local function staysTheSame(seconds)
    for _ = 1, seconds do
        frame();
        assert(overlay.visible and overlay.text == beforeZoning, overlay.text);
    end
end
incoming(0x00B, string.char(2) .. string.rep('\0', 0x1B));
memory = fixture.memory({ loginStatus = 0, jobsEmpty = true, spellsReady = false });
staysTheSame(5);
memory = fixture.memory({ jobsEmpty = true, spellsReady = false });
staysTheSame(3);
incoming(0x00A, u32(1234567) .. string.rep('\0', 0x100));
staysTheSame(3);
incoming(0x01D, u32(1) .. u32(0));
staysTheSame(3);
memory = fixture.memory({ dragoonLevel = 75, puppetmasterLevel = 75, spellsReady = false });
staysTheSame(3);
output = {};
command('/unbound export', true);
assert(#requests == requestsBeforeZoning and said('Finish zoning'));
output = {};
command('/unbound backup', true);
assert(said('Finish zoning'));
memory = loadedMemory;
staysTheSame(3);
output = {};
incoming(0x00B, string.char(2) .. string.rep('\0', 0x1B));
staysTheSame(70);
incoming(0x00A, u32(1234567) .. string.rep('\0', 0x100));
staysTheSame(5);
frame(45);
assert(overlay.visible and ticked('Quests') and ticked('Automaton'));
command('/unbound checklist', true);
frame();
assert(overlay.visible == false);
command('/unbound checklist', true);
frame();
assert(overlay.visible == true);
incoming(0x00B, string.char(1) .. string.rep('\0', 0x1B));
frame();
assert(overlay.visible == false);
events.unload();

print = realPrint;
print('Full addon passed the checklist, confirmation and website request checks.');
assert(overlay.destroyed == #overlay.objects);
