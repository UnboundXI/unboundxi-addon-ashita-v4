local library = assert(arg[1], 'Pass the Ashita addons/libs directory.');
local folder = assert(arg[2], 'Pass an empty folder for the test backup.');
package.path = './?.lua;' .. library .. '/?.lua;' .. package.path;

T = T or function(value) return value; end;
string.fmt = string.fmt or string.format;
local loaded, json = pcall(require, 'json');
if not loaded then
    local legacyJson = require('json.json');
    json = { encode = function(value) return legacyJson:encode(value); end, decode = function(text) return legacyJson:decode(text); end };
end
local capture = require('unboundxi_capture');
local backup = require('unboundxi_backup');
local fixture = dofile('tests/pilot-fixture.lua');
local reference = 1796428800;

local function word(value) return string.char(value % 256, math.floor(value / 256) % 256); end
local function u32(value) return word(value % 65536) .. word(math.floor(value / 65536)); end
local function zero(count) return string.rep('\0', count); end

local observed, state = {}, {};
local function send(id, data, flags)
    local event = { id = id, data = data, injected = flags == 'injected', blocked = false };
    capture.receivePacket(observed, event, reference);
    backup.receivePacket(state, event, observed.character);
end
local function zone(character)
    send(0x00A, zero(4) .. u32(character) .. zero(0x7C));
end
local function log(port, fill)
    return zero(4) .. string.rep(string.char(fill), 32) .. word(port) .. zero(2);
end

local options = { puppetmasterLevel = 75 };
local memory = fixture.memory(options);
local player, inventory = memory.GetPlayer(), memory.GetInventory();
player.GetTitle = function() return 77; end;
local getItem = inventory.GetContainerItem;
inventory.GetContainerItem = function(self, container, slot)
    if container == 0 and slot == 3 then return { Id = 2488, Count = 99, Flags = 0, Price = 0, Extra = zero(28) }; end
    return getItem(self, container, slot);
end;
local function build()
    local snapshot = assert(capture.readCharacter(memory, 'backup', '0.2.18', reference, fixture.resources(), observed));
    return backup.build(memory, snapshot, observed, state), snapshot;
end

local empty = build();
assert(#empty.not_captured == 4 and empty.quest_mission_packets == nil and empty.currencies == nil);

zone(1234567);
send(0x044, zero(4) .. string.char(18, 1, 0, 0, 2, 0x21, 1) .. zero(13) .. string.char(6, 0, 0, 0, 3, 0, 0, 0)
    .. zero(24) .. string.char(2) .. zero(31) .. 'Luron' .. zero(11));
send(0x044, zero(4) .. string.char(16) .. zero(0x63));
zone(1234567);
send(0x056, log(0x30, 1));
send(0x056, log(0x38, 2));
send(0x056, log(0x90, 3));
send(0x056, log(0x108, 9), 'injected');
send(0x056, zero(4) .. u32(2) .. u32(5) .. u32(6) .. u32(7) .. u32(0) .. word(0x321) .. word(0) .. zero(8) .. word(0xFFFF) .. zero(2));
send(0x113, zero(4) .. u32(11) .. u32(12) .. u32(13) .. word(14) .. zero(0x58 - 0x12) .. word(21) .. word(22) .. word(23) .. zero(0xA0));

local document, snapshot = build();
assert(document.addon == 'charcapture' and document.created_by == 'unboundxi');
assert(document.character.name == 'Wayfarer' and document.character.title == 77 and document.character.nation == 2);
assert(document.jobs.levels['1'] == 75 and document.jobs.main == 1);
assert(snapshot.fields.automaton.status == 'observed' and #document.automaton.parts == 5 and document.automaton.name == 'Luron');
assert(document.quest_mission_packets['0030'] == string.rep('01', 32) and document.quest_mission_packets['0038'] == string.rep('02', 32));
assert(document.quest_mission_packets.ffff:sub(41, 44) == '2103' and document.quest_mission_packets['0108'] == nil);
assert(document.currencies.sandoria_cp == 11 and document.currencies.windurst_cp == 13 and document.currencies.beastman_seal == 14);
assert(document.currencies.chocobuck_sandoria == 21 and document.currencies.chocobuck_bastok == 22 and document.currencies.chocobuck_windurst == 23);
assert(document.inventory['0'][3].id == 2488 and document.inventory['0'][3].count == 99);
for _, item in ipairs(snapshot.fields.inventory.value) do assert(item.id ~= 2488); end
assert(document.equipment['0'].id == 16645 and document.spells[1] == 4);
assert(#document.not_captured == 1 and document.not_captured[1]:find('merit upgrades', 1, true));

local created = {};
local path = assert(backup.save(document, { folder }, function(name) created[#created + 1] = name; end, json.encode, reference));
assert(created[1] == folder and path:match('Wayfarer_%d+%-%d+%-%d+_%d+%.json$'));
local file = assert(io.open(path, 'rb'));
local text = file:read('*a');
file:close();
assert(json.decode(text).inventory['0'][3].id == 2488);
assert(backup.save(document, { folder .. '\\missing' }, function() end, json.encode, reference) == nil);
assert(backup.save(document, { folder }, function() end, function() error('No.'); end, reference) == nil);

zone(777777);
assert(observed.automaton == nil and next(state.logs) == nil and next(state.chocobucks) == nil);
local other = build();
assert(other.quest_mission_packets == nil and other.currencies == nil);
print('Local backup checks passed.');
