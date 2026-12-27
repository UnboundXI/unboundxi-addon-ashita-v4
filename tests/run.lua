local library = assert(arg[1], 'Pass the Ashita v4 addons/libs directory.');
package.path = library .. '/?.lua;' .. package.path;
T = function(value) return value; end;

local json = require('json');
local capture = require('unboundxi_capture');
local endpoint = require('unboundxi_endpoint');
local flow = require('unboundxi_flow');
local fixture = dofile('tests/pilot-fixture.lua');

local reference = 1796428800;
local function snapshot(options)
    return capture.readCharacter(fixture.memory(options), 'unboundxi-test', '0.1.0', reference, fixture.resources());
end

local draft = assert(snapshot());
local slip = assert(capture.readCharacter(fixture.memory({ storageSlip = true }), 'unboundxi-test', '0.1.9', reference,
    fixture.resources(), nil, require('unboundxi_slips')));
assert(slip.fields.inventory.value[3].name == 'Storage Slip 01');
assert(slip.fields.inventory.slip_item_names['16084'] == "Ares' Mask");
assert(draft.source_character.name == 'Wayfarer');
assert(draft.source_character.id == 1234567);
assert(draft.fields.jobs.value[1].level == 75);
assert(draft.fields.jobs.value[22].level == 0);
assert(draft.fields.crafts.value[1].id == 0);
assert(draft.fields.crafts.value[1].level == 45);
assert(draft.fields.crafts.status == 'observed');
assert(draft.fields.abilities == nil);
assert(draft.fields.titles == nil);
assert(#draft.fields.weapon_skills.value == 2 and draft.fields.weapon_skills.value[1].id == 9 and draft.fields.weapon_skills.value[2].id == 45);
assert(draft.fields.spells.value[1].id == 4 and #draft.fields.spells.value == 1);
assert(draft.fields.key_items.value[1].id == 284);
assert(assert(snapshot({ spellsReady = false })).fields.spells.status == 'unloaded');
assert(draft.fields.inventory.value[1].quantity == 12);
assert(draft.fields.inventory.value[2].id == draft.fields.inventory.value[1].id);
assert(draft.fields.inventory.value[2].quantity == 7);
assert(draft.fields.inventory.containers[3].status == 'unloaded');
assert(draft.fields.gil.status == 'observed' and draft.fields.gil.value == 0);
assert(draft.fields.missions.status == 'unavailable');
assert(draft.endpoint.status == 'unknown');
assert(draft.fields.location.value.rotation == nil);
local facing = { character = draft.source_character.id };
local positionUpdate = string.rep('\0', 0x14) .. string.char(193) .. string.rep('\0', 11);
capture.rememberFacing(facing, { data = positionUpdate }, reference);
local function locationAt(time)
    return assert(capture.readCharacter(fixture.memory(), 'unboundxi-test', '0.2.8', time, fixture.resources(), facing)).fields.location.value;
end
assert(locationAt(reference + 1).rotation == 193);
assert(locationAt(reference + 3).rotation == nil);
capture.receivePacket(facing, { id = 0x00A, data = string.rep('\0', 4) .. string.char(135, 214, 18, 0) });
assert(facing.character == draft.source_character.id);
assert(locationAt(reference + 1).rotation == nil);
local function balancePacket(id, length, values)
    local bytes = {};
    for index = 1, length do bytes[index] = '\0'; end
    for offset, value in pairs(values) do bytes[offset + 1] = string.char(value); end
    return { id = id, data = table.concat(bytes) };
end
local function balancesFrom(state)
    return assert(capture.readCharacter(fixture.memory(), 'unboundxi-test', '0.2.17', reference, fixture.resources(), state));
end
local function amountOf(snapshot, id)
    for _, record in ipairs(snapshot.fields.currencies.value or {}) do
        if record.id == id then return record.amount; end
    end
end
local function hasStored(snapshot) return snapshot.fields.currencies.reason ~= capture.missingBalancesReason; end
assert(not hasStored(draft));
assert(draft.fields.currencies.reason == capture.missingBalancesReason);
local purse = {};
assert(not capture.hasRecentBalances(purse, reference));
capture.receivePacket(purse, balancePacket(0x113, 0xF8, { [0x10] = 12 }), reference);
assert(not capture.hasRecentBalances(purse, reference));
capture.receivePacket(purse, { id = 0x00A, data = string.rep('\0', 4) .. string.char(135, 214, 18, 0) });
capture.receivePacket(purse, balancePacket(0x05E, 0xB4, { [0x90] = 5, [0xB0] = 9 }), reference);
local early = balancesFrom(purse);
assert(not capture.hasRecentBalances(purse, reference) and not hasStored(early));
assert(early.fields.currencies.status == 'partial' and amountOf(early, 'imperial_standing') == 9);
assert(amountOf(early, 'beastman_seal') == nil);
assert(early.fields.currencies.reason == capture.missingBalancesReason);
capture.receivePacket(purse, balancePacket(0x113, 0x20, { [0x10] = 12 }), reference);
assert(not capture.hasRecentBalances(purse, reference) and not hasStored(balancesFrom(purse)));
local blockedBalances = balancePacket(0x113, 0xF8, {});
blockedBalances.blocked = true;
capture.receivePacket(purse, blockedBalances, reference);
assert(not capture.hasRecentBalances(purse, reference));
capture.receivePacket(purse, balancePacket(0x113, 0xF8, {}), reference);
local emptyPurse = balancesFrom(purse);
assert(capture.hasRecentBalances(purse, reference) and hasStored(emptyPurse));
assert(amountOf(emptyPurse, 'beastman_seal') == 0 and amountOf(emptyPurse, 'therion_ichor') == 0);
capture.receivePacket(purse, balancePacket(0x113, 0xF8, { [0x10] = 131, [0x12] = 42, [0x20] = 7, [0x54] = 3, [0x80] = 8, [0xA0] = 6 }), reference);
local fullPurse = balancesFrom(purse);
assert(amountOf(fullPurse, 'beastman_seal') == 131 and amountOf(fullPurse, 'kindred_seal') == 42);
assert(amountOf(fullPurse, 'guild_points_fishing') == 7 and amountOf(fullPurse, 'fellow_points') == 3);
assert(amountOf(fullPurse, 'assault_leujaoam_sanctum') == 8 and amountOf(fullPurse, 'therion_ichor') == 6);
assert(fullPurse.fields.currencies.reason == 'Last currencies the game showed.');
capture.receivePacket(purse, { id = 0x00A, data = string.rep('\0', 4) .. string.char(135, 214, 18, 0) });
assert(capture.hasRecentBalances(purse, reference));
capture.receivePacket(purse, balancePacket(0x113, 0x20, { [0x10] = 9 }), reference);
assert(not capture.hasRecentBalances(purse, reference));
assert(amountOf(balancesFrom(purse), 'beastman_seal') == 9 and amountOf(balancesFrom(purse), 'guild_points_fishing') == nil);
capture.receivePacket(purse, balancePacket(0x113, 0xF8, { [0x10] = 131 }), reference);
assert(capture.hasRecentBalances(purse, reference + 300) and not capture.hasRecentBalances(purse, reference + 301));
local heldDraft = balancesFrom(purse);
capture.receivePacket(purse, balancePacket(0x113, 0x20, { [0x10] = 9 }), reference);
local partialDraft = balancesFrom(purse);
assert(not hasStored(partialDraft));
capture.noticeSentPacket(purse, { id = 0x036 });
capture.receivePacket(purse, balancePacket(0x113, 0xF8, { [0x10] = 131 }), reference);
local function balancesAt(time)
    return assert(capture.readCharacter(fixture.memory(), 'unboundxi-test', '0.2.17', time, fixture.resources(), purse));
end
assert(amountOf(balancesAt(reference + 300), 'beastman_seal') == 131);
local outdated = balancesAt(reference + 301);
assert(not hasStored(outdated) and amountOf(outdated, 'beastman_seal') == nil);
assert(amountOf(outdated, 'imperial_standing') ~= nil);
assert(outdated.fields.currencies.reason == capture.missingBalancesReason);
for _, id in ipairs({ 0x036, 0x05B, 0x05C }) do
    capture.receivePacket(purse, balancePacket(0x113, 0xF8, {}), reference);
    capture.noticeSentPacket(purse, { id = 0x015 });
    capture.noticeSentPacket(purse, { id = id, blocked = true });
    assert(capture.hasRecentBalances(purse, reference));
    capture.noticeSentPacket(purse, { id = id });
    assert(not capture.hasRecentBalances(purse, reference) and not hasStored(balancesFrom(purse)));
end
capture.receivePacket(purse, balancePacket(0x113, 0xF8, {}), reference);
capture.receivePacket(purse, { id = 0x00A, data = string.rep('\0', 4) .. string.char(1, 2, 3, 0) });
assert(not capture.hasRecentBalances(purse, reference) and not hasStored(balancesFrom(purse)));
capture.receivePacket(purse, balancePacket(0x113, 0xF8, {}), reference);
assert(capture.hasRecentBalances(purse, reference) and not hasStored(balancesFrom(purse)));
capture.receivePacket(purse, { id = 0x00B, data = string.rep('\0', 4) .. string.char(1) });
assert(not capture.hasRecentBalances(purse, reference));
local function login(id) capture.receivePacket(purse, { id = 0x00A, data = string.rep('\0', 4) .. id }, reference); end
local function reply(time) capture.receivePacket(purse, balancePacket(0x113, 0xF8, {}), time); end
local function send(id, time, blocked) capture.noticeSentPacket(purse, { id = id, blocked = blocked }, time); end
login(string.char(135, 214, 18, 0));
send(0x10F, reference);
send(0x036, reference);
reply(reference);
assert(not capture.hasRecentBalances(purse, reference));
send(0x10F, reference);
reply(reference);
assert(capture.hasRecentBalances(purse, reference));
send(0x10F, reference);
send(0x036, reference);
send(0x10F, reference);
reply(reference);
assert(not capture.hasRecentBalances(purse, reference));
reply(reference);
assert(capture.hasRecentBalances(purse, reference));
send(0x10F, reference);
send(0x036, reference);
send(0x10F, reference + 31);
reply(reference + 31);
assert(capture.hasRecentBalances(purse, reference + 31));
send(0x10F, reference + 40);
send(0x036, reference + 40);
send(0x10F, reference + 41);
reply(reference + 41);
assert(not capture.hasRecentBalances(purse, reference + 41));
send(0x10F, reference + 42);
reply(reference + 42);
assert(capture.hasRecentBalances(purse, reference + 42));
send(0x10F, reference + 80);
send(0x036, reference + 80);
login(string.char(135, 214, 18, 0));
reply(reference + 81);
assert(capture.hasRecentBalances(purse, reference + 81));
send(0x10F, reference + 120, true);
send(0x036, reference + 120);
reply(reference + 120);
assert(capture.hasRecentBalances(purse, reference + 120));
local bags = assert(snapshot({ inventoryCapacity = 70 })).fields.quests;
assert(bags.status == 'partial' and bags.value.inferred_gobbiebag.inventory_capacity == 70);
assert(table.concat(bags.value.inferred_gobbiebag.completed_quest_ids, ',') == '27,28,29,30,74,75,93,94');
assert(assert(snapshot({ inventoryCapacity = 71 })).fields.quests.status == 'unavailable');
assert(assert(snapshot({ unknownGil = true })).fields.gil.status == 'unavailable');
assert(snapshot({ loginStatus = 0 }) == nil);
assert(snapshot({ zoning = 1 }) == nil);
assert(snapshot({ changeInventory = true }) == nil);

local pup = { character = draft.source_character.id };
local extendedJob = string.rep('\0', 4) .. string.char(18, 0, 0, 0, 2, 0x21, 1) ..
    string.rep('\0', 13) .. string.char(6, 0, 0, 0, 3, 0, 0, 0) ..
    string.rep('\0', 24) .. string.char(2) .. string.rep('\0', 31);
capture.receivePacket(pup, { id = 0x044, data = extendedJob, injected = true });
assert(pup.automaton == nil);
capture.receivePacket(pup, { id = 0x044, data = extendedJob:sub(1, 0x57) });
assert(pup.automaton == nil);
capture.receivePacket(pup, { id = 0x044, data = extendedJob });
assert(table.concat(pup.automaton.parts, ',') == '8193,8194,8224,8225,8449');
local pupMemory = fixture.memory({ mainJob = 18, puppetmasterLevel = 75 });
assert(capture.hasJob(pupMemory, 18) and not capture.hasJob(fixture.memory(), 18));
local pupSnapshot = assert(capture.readCharacter(pupMemory, 'unboundxi-test', '0.2.15', reference, fixture.resources(), pup));
local automaton = pupSnapshot.fields.automaton;
assert(automaton.status == 'observed');
assert(automaton.value.parts[5].name == 'Strobe');
assert(automaton.value.equipped.head == 8194 and automaton.value.equipped.frame == 8225);
assert(automaton.value.equipped.slots[1] == 8449 and automaton.value.equipped.slots[12] == 0);
local nonPup = fixture.memory({ puppetmasterLevel = 75 });
assert(assert(capture.readCharacter(nonPup, 'unboundxi-test', '0.2.15', reference, fixture.resources(), pup)).fields.automaton.status == 'observed');
assert(automaton.value.name == nil);
local function namedJob(name) return extendedJob .. name .. string.rep('\0', 16 - #name); end
capture.receivePacket(pup, { id = 0x044, data = namedJob('Luron') .. string.rep('\0', 0x20) });
assert(pup.automatonName == 'Luron');
capture.receivePacket(pup, { id = 0x044, data = extendedJob .. 'Drille\0Garbage!!' });
assert(pup.automatonName == 'Drille');
capture.receivePacket(pup, { id = 0x044, data = namedJob('Porlo-Moperlo123') });
assert(pup.automatonName == 'Porlo-Moperlo123');
capture.receivePacket(pup, { id = 0x044, data = namedJob('') });
assert(pup.automatonName == nil);
capture.receivePacket(pup, { id = 0x044, data = namedJob('Bad\1Name') });
assert(pup.automatonName == nil);
capture.receivePacket(pup, { id = 0x044, data = (namedJob('Luron'):sub(1, 0x67)) });
assert(pup.automatonName == nil and #pup.automaton.parts == 5);
local function takeWith(options, observed)
    return assert(capture.readCharacter(fixture.memory(options), 'unboundxi-test', '0.2.16', reference, fixture.resources(), observed)).fields;
end
local function spellsWith(getSpell, hasSpell)
    local resources, source = fixture.resources(), fixture.memory();
    local readPlayer = source.GetPlayer;
    resources.GetSpellById = getSpell;
    source.GetPlayer = function(self)
        local player = readPlayer(self);
        player.HasSpell = hasSpell or player.HasSpell;
        return player;
    end
    return assert(capture.readCharacter(source, 'unboundxi-test', '0.2.16', reference, resources)).fields.spells;
end
local unnamed = spellsWith(function() return nil; end);
assert(unnamed.status == 'partial' and #unnamed.value == 1 and unnamed.value[1].id == 4 and unnamed.value[1].name == nil);
assert(spellsWith(function() return nil; end, function() return false; end).status == 'unavailable');
local unlearned = spellsWith(function(_, id) return { Id = id }; end, function() return false; end);
assert(unlearned.status == 'partial' and #unlearned.value == 0);
dofile('tests/names.lua')(function(unreadable, names)
    local resources = fixture.resources();
    local entry = { Name = unreadable or { [1] = names.default, [2] = names.japanese, [3] = names.english } };
    resources.GetItemById = function() return entry; end;
    resources.GetSpellById = function(_, id) if id == 4 then return entry; end end;
    return assert(capture.readCharacter(fixture.memory({ mainJob = 18, puppetmasterLevel = 75, storageSlip = true }),
        'unboundxi-test', '0.2.16', reference, resources, pup, require('unboundxi_slips'))).fields;
end);
assert(takeWith({ mainJob = 18, puppetmasterLevel = 75, petName = 'Tournefoux' }, pup).automaton.value.name == 'Tournefoux');
capture.receivePacket(pup, { id = 0x044, data = namedJob('Luron') });
assert(takeWith({ mainJob = 18, puppetmasterLevel = 75, petName = 'Tournefoux' }, pup).automaton.value.name == 'Luron');
assert(takeWith({ mainJob = 18, puppetmasterLevel = 75 }, pup).automaton.value.name == 'Luron');
local unobserved = takeWith({ mainJob = 18, puppetmasterLevel = 75, petName = 'Genta' });
assert(unobserved.automaton.status == 'unavailable' and unobserved.automaton.value.name == 'Genta');
local supportPup = takeWith({ puppetmasterLevel = 75, petName = 'Genta' }, pup).automaton;
assert(supportPup.status == 'observed' and supportPup.value.name == 'Luron' and #supportPup.value.parts == 5);
assert(takeWith({ mainJob = 18, puppetmasterLevel = 75 }).automaton.value == nil);
assert(takeWith({ puppetmasterLevel = 75, petName = 'Genta' }).automaton.value == nil);
assert(takeWith({ mainJob = 18, puppetmasterLevel = 75, petName = 'Ifrit' }).automaton.value == nil);
assert(takeWith({ mainJob = 18, puppetmasterLevel = 75, petName = 'Azure' }).automaton.value == nil);
local dragoonSupport = { character = draft.source_character.id };
local supportJob = extendedJob:sub(1, 5) .. string.char(1) .. extendedJob:sub(7);
capture.receivePacket(dragoonSupport, { id = 0x044, data = supportJob .. 'Luron' .. string.rep('\0', 11) });
local drgPup = takeWith({ mainJob = 14, dragoonLevel = 75, puppetmasterLevel = 37, petName = 'Firewing' }, dragoonSupport);
assert(drgPup.automaton.status == 'observed' and drgPup.automaton.value.name == 'Luron' and #drgPup.automaton.value.parts == 5);
assert(drgPup.wyvern.status == 'observed' and drgPup.wyvern.value.name == 'Firewing');
local muffinSupport = { character = draft.source_character.id };
capture.receivePacket(muffinSupport, { id = 0x044, data = supportJob .. 'Muffin' .. string.rep('\0', 10) });
local drgMuffin = takeWith({ mainJob = 14, subJob = 18, dragoonLevel = 75, puppetmasterLevel = 37, petName = 'Muffin' }, muffinSupport);
assert(drgMuffin.automaton.value.name == 'Muffin');
assert(drgMuffin.wyvern.status == 'unavailable' and drgMuffin.wyvern.value == nil and drgMuffin.wyvern.reason == capture.sharedPetNameNotice);
local unknownPet = takeWith({ mainJob = 14, dragoonLevel = 75, petName = 'muffin' }).wyvern;
assert(unknownPet.status == 'unavailable' and unknownPet.value == nil and unknownPet.reason == capture.sharedPetNameNotice);
local renamedSupport = { character = draft.source_character.id };
capture.receivePacket(renamedSupport, { id = 0x044, data = supportJob .. 'Firewing' .. string.rep('\0', 8) });
local namedAfterAutomaton = takeWith({ mainJob = 14, subJob = 18, dragoonLevel = 75, puppetmasterLevel = 37, petName = 'Firewing' }, renamedSupport);
assert(namedAfterAutomaton.wyvern.status == 'unavailable' and namedAfterAutomaton.wyvern.value == nil);
assert(takeWith({ mainJob = 18, puppetmasterLevel = 75, petName = 'Muffin' }).automaton.value == nil);
local bare = { character = draft.source_character.id };
local emptyJob = string.rep('\0', 4) .. string.char(18) .. string.rep('\0', 0x58 - 5);
capture.receivePacket(bare, { id = 0x044, data = emptyJob .. 'Drille' .. string.rep('\0', 10) });
assert(bare.automaton == nil and bare.automatonName == 'Drille');
local bareTake = takeWith({ mainJob = 18, puppetmasterLevel = 75 }, bare).automaton;
assert(bareTake.status == 'unavailable' and bareTake.value.name == 'Drille');
assert(takeWith({}).wyvern == nil);
local wyvern = takeWith({ mainJob = 14, dragoonLevel = 75, petName = 'Karav-Marav' }).wyvern;
assert(wyvern.status == 'observed' and wyvern.value.name == 'Karav-Marav');
local resting = takeWith({ mainJob = 14, dragoonLevel = 75 }).wyvern;
assert(resting.status == 'unavailable' and resting.value == nil and resting.reason == capture.dragoonNotice);
assert(takeWith({ dragoonLevel = 75, petName = 'Azure' }).wyvern.status == 'unavailable');
assert(takeWith({ mainJob = 14, dragoonLevel = 75, petName = 'Azure\0Trailing' }).wyvern.value.name == 'Azure');
assert(takeWith({ mainJob = 14, dragoonLevel = 75, petName = 'Seventeen-letters' }).wyvern.status == 'unavailable');
assert(takeWith({ mainJob = 14, dragoonLevel = 75, petName = 'majha' }).wyvern.value.name == 'majha');
for _, other in ipairs({ 'Carbuncle', 'Luron', 'Ifrit' }) do
    local charmed = takeWith({ mainJob = 14, dragoonLevel = 75, petName = other }).wyvern;
    assert(charmed.status == 'unavailable' and charmed.value == nil);
end
assert(capture.hasJob(fixture.memory({ dragoonLevel = 1 }), 14) and not capture.hasJob(fixture.memory(), 14));
local jobInfo = string.rep('\0', 0x48 + 14) .. string.char(30) .. string.rep('\0', 3) .. string.char(0) .. string.rep('\0', 0x60);
capture.receivePacket(pup, { id = 0x01B, data = jobInfo });
capture.receivePacket(pup, { id = 0x00B, data = string.rep('\0', 4) .. string.char(1) });
assert(pup.automaton == nil and pup.automatonName == nil);

local address = '203.0.113.17';
local lookups = 0;
local words = { [65538] = 70000, [70000] = 80000, [80000] = 203 + 113 * 65536 + 17 * 16777216 };
local scanner = {
    get_base = function(module) assert(module == 'FFXiMain.dll'); return 65536; end,
    get_size = function() return 4096; end,
    find = function() lookups = lookups + 1; return 65536; end,
};
local reader = endpoint.reader(scanner, function(pointer) return words[pointer]; end);
assert(reader() == address and reader() == address and lookups == 1);
words[80000] = 0;
assert(reader() == nil);
words[80000] = 255 + 16777216;
assert(reader() == nil);
words[80000] = 203 + 113 * 65536 + 17 * 16777216;
words[70000] = nil;
assert(reader() == nil);
assert(endpoint.valid(address));
assert(not endpoint.valid('103.001.113.17'));
assert(not endpoint.valid('0.0.0.0'));
assert(not endpoint.valid('203.0.113.17:54230'));
assert(not endpoint.valid('203.0.113.256'));

local function verifiedCapture(read)
    return capture.readCharacter(fixture.memory(), nil, '0.2.3', reference, fixture.resources(), nil, nil, read);
end
assert(verifiedCapture(function() return nil; end) == nil);
local zoneReads = 0;
assert(verifiedCapture(function()
    zoneReads = zoneReads + 1;
    return zoneReads == 1 and address or '203.0.113.18';
end) == nil and zoneReads == 2);
local verifiedDraft = assert(verifiedCapture(function() return address; end));
assert(verifiedDraft.source_id == nil and verifiedDraft.endpoint.ip == address);
assert(verifiedDraft.endpoint.status == 'observed' and verifiedDraft.endpoint.kind == 'client_zone_address');

assert(flow.validateOrigin('http://127.0.0.1:3000/') == 'http://127.0.0.1:3000');
assert(flow.validateOrigin('https://Game.Example:00443') == 'https://game.example:443');
assert(flow.validateOrigin('http://game.example') == nil);
assert(flow.validateOrigin('http://127.0.0.1.game.example') == nil);
assert(flow.validateOrigin('https://game.example@malicious.example') == nil);
assert(flow.validateOrigin('https://game.example/prefix') == nil);

local now, payload, notified, requests, links = 0, nil, {}, {}, {};
local site = 'http://127.0.0.1:3000';
local nonce = 'fixture-challenge-ee000';
local device = 'fixture-device-code-nn';
local clientKey = string.rep('a', 43);
local requestKey = string.rep('b', 43);

local fake = {
    now = function() return now; end,
    cancel = function() end,
    openBrowser = function(url) links[#links + 1] = url; return true; end,
    start = function(url, body, token, statusOnly)
        local entry = { url = url, body = json.decode(body), token = token, statusOnly = statusOnly };
        requests[#requests + 1] = entry;
        return entry;
    end,
    poll = function()
        local nextResponse = assert(payload);
        payload = nil;
        if type(nextResponse) == 'number' then return 'complete', '', nextResponse; end
        if nextResponse[1] == 'error' then return 'error', nextResponse[2]; end
        return 'complete', json.encode(nextResponse), 200;
    end,
    sha256 = function(value)
        assert(value:sub(1, #nonce + 1) == nonce .. '\n');
        local captured = json.decode(value:sub(#nonce + 2));
        assert(captured.fields.inventory.value[2].quantity == 7);
        return string.rep('a', 64);
    end,
};

local attempt = flow.new({
    transport = fake,
    json = json,
    origin = site,
    notify = function(message) notified[#notified + 1] = message; end,
});
local function completeLogin(key)
    assert(requests[#requests].url == site .. '/api/addon/login');
    assert(requests[#requests].body.source_character == nil);
    payload = { client_key = key, browser_url = site .. '/auth/addon?request=' .. requestKey, expires_in = 90, interval = 2 };
    attempt:update();
    assert(links[#links] == site .. '/auth/addon?request=' .. requestKey);
    now = now + 2;
    attempt:update();
    assert(requests[#requests].url == site .. '/api/addon/login/status');
    assert(requests[#requests].body.client_key == key);
    assert(requests[#requests].statusOnly);
    payload = 204;
    attempt:update();
end

assert(attempt:begin(draft));
completeLogin(clientKey);
assert(attempt:isActive());
assert(#notified == 0);
requests = { requests[#requests] };
assert(requests[1].url == site .. '/api/transfer/device');
assert(requests[1].token == clientKey);
assert(requests[1].body.source_id == 'unboundxi-test');
assert(requests[1].body.source_character.name == 'Wayfarer');
assert(requests[1].body.preview);
assert(not attempt:begin(draft));
payload = {
    device_code = device,
    challenge = nonce,
    browser_url = site .. '/transfer?request=' .. requestKey,
    expires_in = 3600,
    interval = 4,
};
attempt:update();
assert(#links == 1);
assert(requests[2].url == site .. '/api/transfer/preview');
assert(requests[2].statusOnly and requests[2].body.acknowledgement == 'status');
assert(requests[2].body.device_code == device);
assert(requests[2].token == clientKey);
assert(requests[2].body.digest == string.rep('a', 64));
payload = { 'error', 'Temporary failure.' };
attempt:update();
assert(attempt:retry());
assert(requests[2].body.snapshot == requests[3].body.snapshot);
payload = 204;
attempt:update();
assert(links[2] == site .. '/transfer?request=' .. requestKey);
assert(not attempt:isActive());
assert(notified[#notified] == 'Finish the import in your browser.');

assert(attempt:begin(draft));
assert(requests[#requests].url == site .. '/api/transfer/device');
assert(requests[#requests].token == clientKey);
payload = 401;
attempt:update();
local refreshedKey = string.rep('c', 43);
completeLogin(refreshedKey);
assert(requests[#requests].url == site .. '/api/transfer/device');
assert(requests[#requests].token == refreshedKey);
payload = 401;
attempt:update();
assert(not attempt:isActive());
assert(notified[#notified]:find('expired', 1, true));

attempt.clientKey = clientKey;

assert(attempt:begin(draft));
payload = {
    device_code = device,
    browser_url = 'https://other.example/transfer?request=' .. requestKey,
    expires_in = 90,
    interval = 4,
};
attempt:update();
assert(not attempt:isActive());
assert(notified[#notified]:find('bad answer', 1, true));

for _, seconds in ipairs({ 3601, 14 }) do
    local refusals = #notified;
    assert(attempt:begin(draft));
    payload = {
        device_code = device,
        challenge = nonce,
        browser_url = site .. '/transfer?request=' .. requestKey,
        expires_in = seconds,
        interval = 4,
    };
    attempt:update();
    assert(not attempt:isActive() and #notified == refusals + 1);
    assert(notified[#notified]:find('bad answer', 1, true));
end

assert(attempt:begin(draft));
now = 100;
attempt:update();
assert(not attempt:isActive());
assert(notified[#notified]:find('expired', 1, true));

attempt = flow.new({
    transport = fake,
    json = json,
    origin = site,
    notify = function(message) notified[#notified + 1] = message; end,
    requireVerifiedSource = true,
});
local beforeVerification = #requests;
assert(not attempt:begin(draft));
assert(not attempt:isActive() and #requests == beforeVerification);

local function resolve(source)
    payload = {
        device_code = device,
        challenge = nonce,
        browser_url = site .. '/transfer?request=' .. requestKey,
        expires_in = 90,
        source_id = source,
        review_only = source == 'catseyexi',
    };
    attempt:update();
end

assert(attempt:begin(verifiedDraft));
completeLogin(clientKey);
local deviceRequest = requests[#requests];
assert(deviceRequest.url == site .. '/api/transfer/device');
assert(deviceRequest.body.source_id == nil);
assert(deviceRequest.body.source_character.name == 'Wayfarer');
assert(deviceRequest.body.endpoint.ip == address);
assert(deviceRequest.body.endpoint.kind == 'client_zone_address');
assert(deviceRequest.body.endpoint.status == 'observed');
local beforeReject = #requests;
resolve(nil);
assert(#requests == beforeReject and not attempt:isActive());
assert(notified[#notified]:find('bad answer', 1, true));
assert(attempt:begin(verifiedDraft));
local beforeForbidden = #requests;
payload = 403;
attempt:update();
assert(#requests == beforeForbidden and not attempt:isActive());
assert(notified[#notified]:find('cannot import from this server', 1, true));

for _, realm in ipairs({ 'horizonxi', 'catseyexi', 'unlisted-203-0-113-17', 'any-new-server' }) do
    assert(attempt:begin(verifiedDraft));
    assert(requests[#requests].body.source_id == nil);
    resolve(realm);
    local reviewNoticeShown = notified[#notified]:find('Staff will review', 1, true) ~= nil;
    assert(reviewNoticeShown == (realm == 'catseyexi'));
    notified[#notified + 1] = '';
    local previewRequest = requests[#requests];
    assert(previewRequest.url == site .. '/api/transfer/preview');
    local submitted = json.decode(previewRequest.body.snapshot);
    assert(submitted.source_id == realm and submitted.endpoint.ip == address);
    assert(submitted.endpoint.status == 'observed' and submitted.endpoint.kind == 'client_zone_address');
    assert(verifiedDraft.source_id == nil);
    payload = { 'error', 'Retry fixture.' };
    attempt:update();
    assert(attempt:retry());
    assert(requests[#requests].body.snapshot == previewRequest.body.snapshot);
    assert(requests[#requests].body.digest == previewRequest.body.digest);
    payload = 204;
    attempt:update();
    assert(not attempt:isActive());
end

if arg[2] ~= nil then
    local out = assert(io.open(arg[2], 'wb'));
    out:write(json.encode(draft), '\n');
    out:close();
end
print('Capture and transfer checks passed.');
