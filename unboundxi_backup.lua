local fromGame = require('unboundxi_packets').fromGame;
local reading = require('unboundxi_reading');
local callGetter, wholeNumberBetween = reading.callGetter, reading.wholeNumberBetween;
local readUnsigned, toHex = reading.readUnsigned, reading.toHex;
local backup = {};

local bagIds = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 };
local chocobuckOffsets = { [0x58] = 'chocobuck_sandoria', [0x5A] = 'chocobuck_bastok', [0x5C] = 'chocobuck_windurst' };
local nationPoints = { [0] = 'sandoria_cp', 'bastok_cp', 'windurst_cp' };
local currencyNames = {
    conquest_sandoria = 'sandoria_cp', conquest_bastok = 'bastok_cp', conquest_windurst = 'windurst_cp',
    beastman_seal = 'beastman_seal', kindred_seal = 'kindred_seal', kindred_crest = 'kindred_crest',
    high_kindred_crest = 'high_kindred_crest', sacred_kindred_crest = 'sacred_kindred_crest',
    ancient_beastcoin = 'ancient_beastcoin', valor_tabs = 'valor_point',
    guild_points_fishing = 'guild_fishing', guild_points_woodworking = 'guild_woodworking',
    guild_points_smithing = 'guild_smithing', guild_points_goldsmithing = 'guild_goldsmithing',
    guild_points_clothcraft = 'guild_weaving', guild_points_leathercraft = 'guild_leathercraft',
    guild_points_bonecraft = 'guild_bonecraft', guild_points_alchemy = 'guild_alchemy',
    guild_points_cooking = 'guild_cooking', ballista_points = 'ballista_point', fellow_points = 'fellow_point',
    research_marks = 'research_mark', moblin_marbles = 'moblin_marble', legion_points = 'legion_point',
    sparks_of_eminence = 'spark_of_eminence', shining_stars = 'shining_star', imperial_standing = 'imperial_standing',
    assault_leujaoam_sanctum = 'leujaoam_assault_point', assault_mamool_ja_training_grounds = 'mamool_assault_point',
    assault_lebros_cavern = 'lebros_assault_point', assault_periqia = 'periqia_assault_point',
    assault_ilrusi_atoll = 'ilrusi_assault_point', tokens = 'nyzul_isle_assault_point', zeni = 'zeni_point',
    jettons = 'jetton', therion_ichor = 'therion_ichor', allied_notes = 'allied_notes', cruor = 'cruor',
    resistance_credits = 'resistance_credit', dominion_notes = 'dominion_note', unity = 'unity_accolades',
};

local function idsOf(group)
    local result = {};
    for _, record in ipairs(group.value or {}) do result[#result + 1] = record.id; end
    return result;
end

local function nilIfEmpty(values)
    if next(values) ~= nil then return values; end
    return nil;
end

function backup.receivePacket(state, event, character)
    if state.character ~= character then
        state.character, state.logs, state.chocobucks = character, {}, {};
    end
    local data = event.data;
    if character == nil or event.injected or event.blocked or type(data) ~= 'string' then return; end
    if event.id == fromGame.questAndMissionLog and #data >= 0x26 then
        state.logs[('%04x'):format(readUnsigned(data, 0x24, 2))] = toHex(data:sub(5, 36));
    elseif event.id == fromGame.currencies then
        for offset, name in pairs(chocobuckOffsets) do state.chocobucks[name] = readUnsigned(data, offset, 2); end
    end
end

local function readBags(inventory)
    local result, count = {}, 0;
    for _, id in ipairs(bagIds) do
        local items = {};
        for slot = 1, wholeNumberBetween(callGetter(inventory, 'GetContainerCountMax', id), 1, 80) or 0 do
            local item = callGetter(inventory, 'GetContainerItem', id, slot);
            local itemId = item and wholeNumberBetween(item.Id, 1, 65534);
            local quantity = item and wholeNumberBetween(item.Count, 1, 4294967295);
            if itemId and quantity then
                items[#items + 1] = {
                    slot = slot, id = itemId, count = quantity,
                    flags = wholeNumberBetween(item.Flags, 0, 4294967295),
                    price = wholeNumberBetween(item.Price, 0, 4294967295),
                    extra = toHex(item.Extra) or '',
                };
                count = count + 1;
            end
        end
        result[tostring(id)] = items;
    end
    return result, count;
end

local function currencies(observed, chocobucks, nation, unity)
    local result = {};
    for name, amount in pairs(observed.balances or {}) do
        if currencyNames[name] ~= nil then result[currencyNames[name]] = amount; end
    end
    if observed.balances ~= nil and observed.balances.conquest_points ~= nil and nationPoints[nation] ~= nil then
        result[nationPoints[nation]] = observed.balances.conquest_points;
    end
    for name, amount in pairs(chocobucks) do result[name] = amount; end
    if unity ~= nil and unity > 0 then result.unity_accolades = unity; end
    return nilIfEmpty(result);
end

function backup.build(memory, snapshot, observed, state)
    local fields = snapshot.fields;
    local player = callGetter(memory, 'GetPlayer');
    local character = snapshot.source_character.id;
    if observed.character ~= character then observed = {}; end
    local received = state.character == character and state or { logs = {}, chocobucks = {} };
    local profile = fields.profile.value or {};
    local appearance = profile.appearance or {};
    local rank = fields.rank.value or {};
    local merits = fields.merits.value or {};
    local experience = fields.experience.value or {};
    local items, itemCount = readBags(callGetter(memory, 'GetInventory'));

    local levels, masterLevels, jobPoints = {}, {}, {};
    for _, job in ipairs(fields.jobs.value or {}) do levels[tostring(job.id)] = job.level; end
    for _, job in ipairs(fields.job_points.value or {}) do
        masterLevels[tostring(job.id)] = job.master_level;
        jobPoints[tostring(job.id)] = { points = job.unspent, spent = job.spent, capacity = job.capacity };
    end
    local combat, craft, upgrades, equipment = {}, {}, {}, {};
    for _, skill in ipairs(fields.combat_skills.value or {}) do
        combat[tostring(skill.id)] = { skill = skill.level };
    end
    for _, skill in ipairs(fields.crafts.value or {}) do
        craft[tostring(skill.id)] = { skill = skill.level, rank = skill.rank };
    end
    for _, merit in ipairs(merits.upgrades or {}) do upgrades[tostring(merit.id)] = merit.rank; end
    for _, gear in ipairs(fields.equipment.value or {}) do
        equipment[tostring(gear.id)] = { container = gear.container, slot = gear.slot, id = gear.item_id or 0 };
    end

    local unityPoints = wholeNumberBetween(callGetter(player, 'GetUnityPoints'), 0, 4294967295);
    local balances = currencies(observed, received.chocobucks, rank.nation, unityPoints);
    local missing = {};
    if next(received.logs) == nil then
        missing[#missing + 1] = 'quests and missions (change zones once, then back up again)';
    end
    if fields.spells.value == nil then missing[#missing + 1] = 'spells (change zones once, then back up again)'; end
    if fields.key_items.value == nil then
        missing[#missing + 1] = 'key items (change zones once, then back up again)';
    end
    if merits.upgrades == nil then
        missing[#missing + 1] = 'merit upgrades (change zones once, then back up again)';
    end
    if not observed.currenciesAnswered then
        missing[#missing + 1] = 'currencies (open Status > Currencies, then back up again)';
    end
    if fields.automaton ~= nil and fields.automaton.status ~= 'observed' then
        missing[#missing + 1] = 'automaton (switch to Puppetmaster as main or support job, then back up again)';
    end

    return {
        schema = 1, addon = 'charcapture', addon_version = snapshot.exporter_version, created_by = 'unboundxi',
        captured_at = snapshot.captured_at,
        character = {
            name = snapshot.source_character.name, server_id = character,
            race = appearance.race, face = appearance.face or appearance.hair, size = appearance.size,
            nation = rank.nation, rank = rank.rank, rank_points = rank.points,
            title = wholeNumberBetween(callGetter(player, 'GetTitle'), 0, 65535),
            homepoint = profile.home_point, residence = profile.residence,
        },
        jobs = {
            main = profile.main_job, main_level = profile.main_level,
            sub = profile.sub_job, sub_level = profile.sub_level,
            levels = levels, master_levels = nilIfEmpty(masterLevels), job_points = nilIfEmpty(jobPoints),
            merits = { points = merits.unspent, max = merits.maximum }, limit_points = merits.limit_points,
            exp = { current = experience.experience, needed = experience.needed },
        },
        skills = { combat = nilIfEmpty(combat), craft = nilIfEmpty(craft) },
        spells = idsOf(fields.spells), weaponskills = idsOf(fields.weapon_skills), key_items = idsOf(fields.key_items),
        gil = fields.gil.value, inventory = items, equipment = nilIfEmpty(equipment),
        look = nilIfEmpty({
            hair = appearance.hair, head = appearance.head, body = appearance.body, hands = appearance.hands,
            legs = appearance.legs, feet = appearance.feet,
            main = appearance.main, sub = appearance.sub, ranged = appearance.ranged,
        }),
        merit_upgrades = nilIfEmpty(upgrades), quest_mission_packets = nilIfEmpty(received.logs), currencies = balances,
        automaton = fields.automaton and fields.automaton.value, wyvern = fields.wyvern and fields.wyvern.value,
        unlocks = fields.unlocks.value, not_captured = missing,
    }, itemCount;
end

function backup.save(document, directories, createDirectory, encode, now)
    local succeeded, text = pcall(encode, document);
    if not succeeded or type(text) ~= 'string' then return nil, 'Could not save the backup.'; end
    for _, directory in ipairs(directories) do pcall(createDirectory, directory); end
    local fileName = document.character.name .. '_' .. os.date('%Y-%m-%d_%H%M%S', now) .. '.json';
    local path = directories[#directories] .. '\\' .. fileName;
    local file = io.open(path, 'wb');
    if file == nil then return nil, 'Could not open the backup folder: ' .. directories[#directories]; end
    local written = file:write(text);
    local closed = file:close();
    if not written or not closed then
        return nil, 'Could not save the backup. Your disk may be full.';
    end
    return path;
end

return backup;
