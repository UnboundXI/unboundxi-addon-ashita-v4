local packets = require('unboundxi_packets');
local reading = require('unboundxi_reading');
local callGetter, wholeNumberBetween = reading.callGetter, reading.wholeNumberBetween;
local readUnsigned, toHex = reading.readUnsigned, reading.toHex;
local fromGame, fromPlayer = packets.fromGame, packets.fromPlayer;
local capture = {};

local jobIds = { dragoon = 14, puppetmaster = 18 };

local containerIds = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 };
local alexandriteItems = { [2488] = true, [5735] = true, [5736] = true };
local combatSkillIds = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 25, 26, 27, 28, 29, 30, 31,
    32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45 };
local conquestCurrencies = {
    [0x90] = 'conquest_points', [0xB0] = 'imperial_standing',
};
local currencyFields = {
    [0x04] = 'conquest_sandoria', [0x08] = 'conquest_bastok', [0x0C] = 'conquest_windurst',
    [0x20] = 'guild_points_fishing', [0x24] = 'guild_points_woodworking', [0x28] = 'guild_points_smithing',
    [0x2C] = 'guild_points_goldsmithing', [0x30] = 'guild_points_clothcraft', [0x34] = 'guild_points_leathercraft',
    [0x38] = 'guild_points_bonecraft', [0x3C] = 'guild_points_alchemy', [0x40] = 'guild_points_cooking',
    [0x50] = 'ballista_points', [0x54] = 'fellow_points', [0x60] = 'research_marks', [0x68] = 'moblin_marbles',
    [0x70] = 'legion_points', [0x74] = 'sparks_of_eminence', [0x78] = 'shining_stars', [0x7C] = 'imperial_standing',
    [0x80] = 'assault_leujaoam_sanctum', [0x84] = 'assault_mamool_ja_training_grounds',
    [0x88] = 'assault_lebros_cavern',
    [0x8C] = 'assault_periqia', [0x90] = 'assault_ilrusi_atoll', [0x94] = 'tokens', [0x98] = 'zeni',
    [0x9C] = 'jettons', [0xA0] = 'therion_ichor', [0xA4] = 'allied_notes', [0xAC] = 'cruor',
    [0xB0] = 'resistance_credits', [0xB4] = 'dominion_notes', [0xE4] = 'unity',
};
local storedCurrencyFields = {
    [0x10] = 'beastman_seal', [0x12] = 'kindred_seal', [0x14] = 'kindred_crest',
    [0x16] = 'high_kindred_crest', [0x18] = 'sacred_kindred_crest', [0x1A] = 'ancient_beastcoin', [0x1C] = 'valor_tabs',
};
local storedBalances = { 'beastman_seal', 'kindred_seal', 'ancient_beastcoin', 'guild_points_fishing',
    'guild_points_woodworking', 'guild_points_smithing', 'guild_points_goldsmithing', 'guild_points_clothcraft',
    'guild_points_leathercraft', 'guild_points_bonecraft', 'guild_points_alchemy', 'guild_points_cooking',
    'ballista_points', 'assault_leujaoam_sanctum', 'assault_mamool_ja_training_grounds', 'assault_lebros_cavern',
    'assault_periqia', 'assault_ilrusi_atoll', 'tokens', 'zeni', 'jettons', 'therion_ichor' };
local wyvernNames = { 'Azure', 'Cerulean', 'Rygor', 'Firewing', 'Delphyne', 'Ember', 'Rover', 'Max', 'Buster', 'Duke',
    'Oscar', 'Maggie', 'Jessie', 'Lady', 'Hien', 'Raiden', 'Lumiere', 'Eisenzahn', 'Pfeil', 'Wuffi', 'George', 'Donryu',
    'Qiqiru', 'Karav-Marav', 'Oboro', 'Darug-Borug', 'Mikan', 'Vhiki', 'Sasavi', 'Tatang', 'Nanaja', 'Khocha', 'Dino',
    'Chomper', 'Huffy', 'Pouncer', 'Fido', 'Lucy', 'Jake', 'Rocky', 'Rex', 'Rusty', 'Himmelskralle', 'Gizmo', 'Spike',
    'Sylvester', 'Milo', 'Tom', 'Toby', 'Felix', 'Komet', 'Bo', 'Molly', 'Unryu', 'Daisy', 'Baron', 'Ginger', 'Muffin',
    'Lumineux', 'Quatrevents', 'Toryu', 'Tataba', 'Etoilazuree', 'Grisnuage', 'Belorage', 'Centonnerre', 'Nouvellune',
    'Missy', 'Amedeo', 'Tranchevent', 'Soufflefeu', 'Etoile', 'Tonnerre', 'Nuage', 'Foudre', 'Hyuh', 'Orage', 'Lune',
    'Astre', 'Waffenzahn', 'Soleil', 'Courageux', 'Koffla-Paffla', 'Venteuse', 'Lunaire', 'Tora', 'Celeste',
    'Galja-Mogalja', 'Gaboh', 'Vhyun', 'Orageuse', 'Stellaire', 'Solaire', 'Wirbelwind', 'Blutkralle', 'Bogen',
    'Junker', 'Flink', 'Knirps', 'Bodo', 'Soryu', 'Wawaro', 'Totona', 'Levian-Movian', 'Kagero', 'Joseph', 'Paparal',
    'Coco', 'Ringo', 'Nonomi', 'Teter', 'Gigima', 'Gogodavi', 'Rurumo', 'Tupah', 'Jyubih', 'Majha',
};
local automatonNames = { 'Luron', 'Drille', 'Tournefoux', 'Chafouin', 'Plaisantin', 'Loustic', 'Histrion', 'Bobeche',
    'Bougrion', 'Rouleteau', 'Allouette', 'Serenade', 'Ficelette', 'Tocadie', 'Caprice', 'Foucade', 'Capillotte',
    'Quenotte', 'Pacotille', 'Comedie', 'Kagekiyo', 'Toraoh', 'Genta', 'Kintoki', 'Koumei', 'Pamama', 'Lobo',
    'Tsukushi', 'Oniwaka', 'Kenbishi', 'Hannya', 'Mashira', 'Nadeshiko', 'E100', 'Koume', 'X-32', 'Poppo', 'Asuka',
    'Sakura', 'Tao', 'Mao', 'Gadget', 'Marion', 'Widget', 'Quirk', 'Sprocket', 'Cogette', 'Lecter', 'Coppelia',
    'Sparky', 'Clank', 'Calcobrena', 'Crackle', 'Ricochet', 'Josette', 'Fritz', 'Skippy', 'Pino', 'Mandarin',
    'Jackstraw', 'Guignol', 'Moppet', 'Nutcracker', 'Erwin', 'Otto', 'Gustav', 'Muffin', 'Xaver', 'Toni', 'Ina',
    'Gerda', 'Petra', 'Verena', 'Rosi', 'Schatzi', 'Warashi', 'Klingel', 'Clochette', 'Campanello', 'Kaiserin',
    'Principessa', 'Butler', 'Graf', 'Caro', 'Cara', 'Mademoiselle', 'Herzog', 'Tramp', 'V-1000', 'Hikozaemon', 'Nine',
    'Acht', 'Quattro', 'Zero', 'Dreizehn', 'Seize', 'Fukusuke', 'Mataemon', 'Kansuke', 'Polichinelle', 'Tobisuke',
    'Sasuke', 'Shijimi', 'Chobi', 'Aurelie', 'Magalie', 'Aurore', 'Caroline', 'Andrea', 'Machinette', 'Clarine',
    'Armelle', 'Reinette', 'Dorlote', 'Turlupin', 'Klaxon', 'Bambino', 'Potiron', 'Fustige', 'Amidon', 'Machin',
    'Bidulon', 'Tandem', 'Prestidige', 'Purute-Porute', 'Bito-Rabito', 'Cocoa', 'Totomo', 'Centurion', 'A7V', 'Scipio',
    'Sentinel', 'Pioneer', 'Seneschal', 'Ginjin', 'Amagatsu', 'Dolly', 'Fantoccini', 'Joe', 'Kikizaru', 'Whippet',
    'Punchinello', 'Charlie', 'Midge', 'Petrouchka', 'Schneider', 'Ushabti', 'Noel', 'Yajirobe', 'Hina', 'Nora',
    'Shoki', 'Kobina', 'Kokeshi', 'Mame', 'Bishop', 'Marvin', 'Dora', 'Data', 'Robin', 'Robby', 'Porlo-Moperlo',
    'Paroko-Puronko', 'Pipima', 'Gagaja', 'Mobil', 'Donzel', 'Archer', 'Shooter', 'Stephen', 'Mk.IV', 'Conjurer',
    'Footman', 'Tokotoko', 'Sancho', 'Sarumaro', 'Picket', 'Mushroom',
};
local eligiblePetNames = {};
for kind, list in pairs({ wyvern = wyvernNames, automaton = automatonNames }) do
    eligiblePetNames[kind] = {};
    for _, name in ipairs(list) do eligiblePetNames[kind][name:lower()] = true; end
end
local conquestNations = { [0] = 'conquest_sandoria', 'conquest_bastok', 'conquest_windurst' };
local activeQuestPorts = {
    [0x50] = 0, [0x58] = 1, [0x60] = 2, [0x68] = 3, [0x70] = 4, [0x78] = 5,
    [0x80] = 6, [0x88] = 7, [0xE0] = 8, [0xF0] = 9, [0x100] = 10,
};
local completedQuestPorts = {
    [0x90] = 0, [0x98] = 1, [0xA0] = 2, [0xA8] = 3, [0xB0] = 4, [0xB8] = 5,
    [0xC0] = 6, [0xC8] = 7, [0xE8] = 8, [0xF8] = 9, [0x108] = 10,
};
local completedMissionPorts = {
    [0xD0] = { 'sandoria', 'bastok', 'windurst', 'zilart' },
    [0xD8] = { 'toau', 'wotg' },
};
local nationLogs = { [0] = 'sandoria', 'bastok', 'windurst' };
local assaultBadges = { 909, 900, 894, 827, 826, 825, 795, 794, 784, 783, 780 };

local function readInteger(object, method, minimum, maximum, ...)
    return wholeNumberBetween(callGetter(object, method, ...), minimum, maximum);
end

local function fieldResult(status, value, reason)
    return { status = status, value = value, reason = reason };
end

local function copyTable(values)
    local result = {};
    for key, value in pairs(values) do result[key] = value; end
    return result;
end

local function resourceName(name)
    if type(name) ~= 'string' then return nil; end
    name = name:gsub('%z+$', '');
    if #name > 0 and #name <= 100 and not name:find('[^ -~]') then return name; end
    return nil;
end

local function validPetName(value)
    if type(value) ~= 'string' then return nil; end
    local name = value:match('^[^%z]*');
    if #name > 0 and #name <= 16 and not name:find('[^ -~]') then return name; end
    return nil;
end

local defaultName, englishName = 1, 3;

local function entryName(entry)
    if entry == nil then return nil; end
    for _, index in ipairs({ defaultName, englishName }) do
        local succeeded, name = pcall(function() return entry.Name[index]; end);
        name = succeeded and resourceName(name) or nil;
        if name ~= nil then return name; end
    end
    return nil;
end

local function hasBit(data, index)
    local byte = data:byte(math.floor(index / 8) + 1);
    return byte ~= nil and math.floor(byte / 2 ^ (index % 8)) % 2 == 1;
end

local function readValues(object, getters, ...)
    local values = {};
    for field, getter in pairs(getters) do
        values[field] = readInteger(object, getter, 0, 4294967295, ...);
    end
    return values;
end

local function readIdentity(memory)
    local player = callGetter(memory, 'GetPlayer');
    local party = callGetter(memory, 'GetParty');
    local inventory = callGetter(memory, 'GetInventory');
    local login = callGetter(player, 'GetLoginStatus');
    local zoning = callGetter(player, 'GetIsZoning');
    local active = callGetter(party, 'GetMemberIsActive', 0);
    local inGame = login == 2 and (zoning == 0 or zoning == false);
    local inParty = active == true or wholeNumberBetween(active, 1, 255) ~= nil;
    if not inGame or not inParty then
        return nil, 'Finish zoning, then try again.';
    end
    local rawName = callGetter(party, 'GetMemberName', 0);
    local name = type(rawName) == 'string' and rawName:gsub('%z+$', '') or '';
    local zone = readInteger(party, 'GetMemberZone', 1, 65535, 0);
    if not name:match('^[A-Za-z]+$') or #name < 3 or #name > 15 or zone == nil then
        return nil, 'Finish zoning, then try again.';
    end
    return {
        player = player,
        inventory = inventory,
        entityIndex = readInteger(party, 'GetMemberTargetIndex', 0, 4095, 0),
        name = name,
        id = readInteger(party, 'GetMemberServerId', 1, 4294967295, 0),
        zone = zone,
        dataFlags = readInteger(player, 'GetDataLoadedFlags', 0, 4294967295),
        inventoryCounter = readInteger(inventory, 'GetContainerUpdateCounter', 0, 4294967295),
        inventoryFlags = readInteger(inventory, 'GetContainerUpdateFlags', 0, 4294967295),
    };
end

local function sameIdentity(identity, later)
    return identity.name == later.name and identity.id == later.id and identity.zone == later.zone
        and identity.dataFlags == later.dataFlags and identity.inventoryCounter == later.inventoryCounter
        and identity.inventoryFlags == later.inventoryFlags;
end

local function jobs(player)
    local records = {};
    local count = 22;
    for id = 1, count do
        local level = readInteger(player, 'GetJobLevel', 0, 255, id);
        if level ~= nil then records[#records + 1] = { id = id, level = level }; end
    end
    if #records == 0 then return fieldResult('unavailable', nil, 'Jobs not loaded.'); end
    if #records < count then return fieldResult('partial', records, 'Some jobs not loaded.'); end
    return fieldResult('observed', records, 'Level 0 can mean locked or not leveled.');
end

local function crafts(player)
    local records = {};
    local missing = false;
    for id = 0, 9 do
        local skill = callGetter(player, 'GetCraftSkill', id);
        local level = readInteger(skill, 'GetSkill', 0, 255);
        local rank = readInteger(skill, 'GetRank', 0, 31);
        if level ~= nil then
            records[#records + 1] = { id = id, level = level, rank = rank };
        end
        if id < 9 and (level == nil or rank == nil) then missing = true; end
    end
    if #records == 0 then return fieldResult('unavailable', nil, 'Crafts not loaded.'); end
    return fieldResult(missing and 'partial' or 'observed', records, 'Craft levels and ranks.');
end

local function combatSkills(player)
    local records = {};
    for _, id in ipairs(combatSkillIds) do
        local skill = callGetter(player, 'GetCombatSkill', id);
        local level = readInteger(skill, 'GetSkill', 0, 32767);
        if level ~= nil then records[#records + 1] = { id = id, level = level }; end
    end
    if #records == 0 then return fieldResult('unavailable', nil, 'Combat skills not loaded.'); end
    return fieldResult('partial', records, 'Combat skill levels.');
end

local function inventoryData(inventory, resources, slipCatalog)
    if inventory == nil then
        return fieldResult('unavailable', nil, 'Inventory not loaded.'),
            fieldResult('unavailable', nil, 'Gil could not be read.');
    end
    local records, containers = {}, {};
    local storedNames = {};
    for _, id in ipairs(containerIds) do
        local maximum = readInteger(inventory, 'GetContainerCountMax', 1, 80, id);
        if maximum == nil then
            containers[#containers + 1] = { id = id, status = 'unloaded' };
        else
            local slotCount = 0;
            for slot = 1, maximum do
                local item = callGetter(inventory, 'GetContainerItem', id, slot);
                if item ~= nil then
                    slotCount = slotCount + 1;
                    local itemId = wholeNumberBetween(item.Id, 1, 65534);
                    local quantity = wholeNumberBetween(item.Count, 1, 4294967295);
                    if itemId ~= nil and quantity ~= nil and not alexandriteItems[itemId] then
                        records[#records + 1] = {
                            container = id, slot = slot, id = itemId, quantity = quantity,
                            name = entryName(callGetter(resources, 'GetItemById', itemId)),
                            index = wholeNumberBetween(item.Index, 0, 65535),
                            flags = wholeNumberBetween(item.Flags, 0, 4294967295),
                            price = wholeNumberBetween(item.Price, 0, 4294967295), extra_hex = toHex(item.Extra),
                        };
                        local stored = slipCatalog and slipCatalog[itemId];
                        if stored ~= nil and type(item.Extra) == 'string' then
                            for index, id in ipairs(stored) do
                                local isStored = id > 0 and index <= 192 and hasBit(item.Extra, index - 1);
                                if isStored and storedNames[tostring(id)] == nil then
                                    storedNames[tostring(id)] = entryName(callGetter(resources, 'GetItemById', id));
                                end
                            end
                        end
                    end
                end
            end
            containers[#containers + 1] = { id = id, status = 'partial', slots_read = slotCount, capacity = maximum,
                item_count = readInteger(inventory, 'GetContainerCount', 0, 80, id) };
        end
    end
    local inventoryGroup = fieldResult('partial', records, 'Loaded bags only.');
    inventoryGroup.containers = containers;
    if next(storedNames) ~= nil then inventoryGroup.slip_item_names = storedNames; end
    local gilEntry = callGetter(inventory, 'GetContainerItem', 0, 0);
    local gil = gilEntry ~= nil and gilEntry.Id == 65535 and wholeNumberBetween(gilEntry.Count, 0, 4294967295) or nil;
    local gilGroup = gil ~= nil and fieldResult('observed', gil)
        or fieldResult('unavailable', nil, 'Gil not loaded.');
    return inventoryGroup, gilGroup;
end

local function currentExperience(player)
    local id = readInteger(player, 'GetMainJob', 1, 22);
    local experience = readInteger(player, 'GetExpCurrent', 0, 4294967295);
    local needed = readInteger(player, 'GetExpNeeded', 0, 4294967295);
    if id == nil or experience == nil then
        return fieldResult('unavailable', nil, 'Experience not loaded.');
    end
    return fieldResult('partial', { job = id, experience = experience, needed = needed }, 'Current job only.');
end

local function hasEveryStoredBalance(balances)
    for _, id in ipairs(storedBalances) do
        if balances[id] == nil then return false; end
    end
    return true;
end

capture.missingBalancesReason = 'Open the main menu, choose Status, then Currencies.';
local balancesMaxAgeSeconds = 300;
local replyMaxWaitSeconds = 30;
local npcDealings = {
    [fromPlayer.tradeWithNpc] = true, [fromPlayer.npcMenuFinished] = true, [fromPlayer.npcMenuWarp] = true,
};

local function balancesFresh(state, now)
    local age = state.balancesAt ~= nil and now - state.balancesAt or -1;
    return age >= 0 and age <= balancesMaxAgeSeconds;
end

local function currentBalances(state, now)
    local balances = copyTable(state.balances or {});
    if not balancesFresh(state, now) then
        for _, id in ipairs(storedBalances) do balances[id] = nil; end
    end
    return balances;
end

function capture.hasRecentBalances(state, now)
    return state.character ~= nil and hasEveryStoredBalance(currentBalances(state, now));
end

local function currencies(player, observed)
    local records, balances = {}, {};
    for id, amount in pairs(observed or {}) do balances[id] = amount; end
    local nation = conquestNations[callGetter(player, 'GetNation')];
    if nation ~= nil and balances.conquest_points ~= nil then
        balances[nation] = balances.conquest_points;
        balances.conquest_points = nil;
    end
    balances.unity = readInteger(player, 'GetUnityPoints', 0, 4294967295) or balances.unity;
    for id, amount in pairs(balances) do records[#records + 1] = { id = id, amount = amount }; end
    table.sort(records, function(a, b) return a.id < b.id; end);
    local reason = hasEveryStoredBalance(balances) and 'Last currencies the game showed.'
        or capture.missingBalancesReason;
    if #records == 0 then return fieldResult('unavailable', nil, reason); end
    return fieldResult('partial', records, reason);
end

local function merits(player, observed)
    local values = readValues(player, {
        unspent = 'GetMeritPoints', maximum = 'GetMeritPointsMax', limit_points = 'GetLimitPoints',
    });
    if observed ~= nil then
        values.upgrades = {};
        for id, rank in pairs(observed) do
            if rank > 0 then values.upgrades[#values.upgrades + 1] = { id = id, rank = rank }; end
        end
        table.sort(values.upgrades, function(a, b) return a.id < b.id; end);
    end
    if next(values) == nil then return fieldResult('unavailable', nil, 'Merits not loaded.'); end
    local reason = observed == nil and 'Merit upgrades not loaded.' or nil;
    return fieldResult('partial', values, reason);
end

local function rank(player)
    local nation = readInteger(player, 'GetNation', 0, 255);
    local rankLevel = readInteger(player, 'GetRank', 0, 255);
    if nation == nil or rankLevel == nil then return fieldResult('unavailable', nil, 'Rank not loaded.'); end
    local rankPoints = readInteger(player, 'GetRankPoints', 0, 4294967295);
    return fieldResult('partial', { nation = nation, rank = rankLevel, points = rankPoints }, 'Current nation only.');
end

local function profile(memory, identity, appearance)
    local values = readValues(identity.player, {
        main_job = 'GetMainJob', main_level = 'GetMainJobLevel', sub_job = 'GetSubJob', sub_level = 'GetSubJobLevel',
        home_point = 'GetHomepoint', residence = 'GetResidence', max_hp = 'GetHPMax', max_mp = 'GetMPMax',
        item_level = 'GetItemLevel', highest_item_level = 'GetHighestItemLevel', superior_level = 'GetSuLevel',
        attack = 'GetAttack', defense = 'GetDefense', unity_faction = 'GetUnityFaction',
    });
    if identity.entityIndex ~= nil then
        values.appearance = readValues(callGetter(memory, 'GetEntity'), {
            race = 'GetRace', hair = 'GetLookHair', head = 'GetLookHead', body = 'GetLookBody', hands = 'GetLookHands',
            legs = 'GetLookLegs', feet = 'GetLookFeet',
            main = 'GetLookMain', sub = 'GetLookSub', ranged = 'GetLookRanged',
        }, identity.entityIndex);
        if next(values.appearance) == nil then values.appearance = nil; end
    end
    if appearance ~= nil then
        values.appearance = values.appearance or {};
        for key, value in pairs(appearance) do values.appearance[key] = value; end
    end
    if next(values) == nil then return fieldResult('unavailable', nil, 'Profile not loaded.'); end
    return fieldResult('partial', values);
end

local function location(memory, identity, observed, now)
    local entity = callGetter(memory, 'GetEntity');
    local index = identity.entityIndex;
    if index == nil or identity.id == nil or callGetter(entity, 'GetServerId', index) ~= identity.id then
        return fieldResult('unavailable', nil, 'Location not loaded.');
    end
    local x = callGetter(entity, 'GetLocalPositionX', index);
    local y = callGetter(entity, 'GetLocalPositionZ', index);
    local z = callGetter(entity, 'GetLocalPositionY', index);
    for _, coordinate in pairs({ x, y, z }) do
        if type(coordinate) ~= 'number' or not (math.abs(coordinate) <= 9999.999) then
            return fieldResult('unavailable', nil, 'Position not loaded.');
        end
    end
    if x == nil or y == nil or z == nil then
        return fieldResult('unavailable', nil, 'Position not loaded.');
    end
    local rotation;
    local mogHouse;
    if observed ~= nil then
        local age = observed.facingAt and (now - observed.facingAt);
        if age ~= nil and age >= 0 and age <= 2 then rotation = observed.facing; end
        if observed.loginState ~= nil then mogHouse = observed.loginState == 1 or observed.loginState == 5; end
    end
    return fieldResult('observed', {
        zone = identity.zone, x = x, y = y, z = z, rotation = rotation, mog_house = mogHouse,
    });
end

local function equippedItems(inventory, resources)
    local slots = {};
    local readCount = 0;
    for id = 0, 15 do
        local gear = callGetter(inventory, 'GetEquippedItem', id);
        if gear ~= nil then
            local index = wholeNumberBetween(gear.Index, 0, 65535);
            if index ~= nil then
                readCount = readCount + 1;
                local container, slot = math.floor(index / 256), index % 256;
                if slot > 0 then
                    local item = callGetter(inventory, 'GetContainerItem', container, slot);
                    local itemId = item and wholeNumberBetween(item.Id, 1, 65534);
                    slots[#slots + 1] = { id = id, index = index, container = container, slot = slot, item_id = itemId,
                        name = itemId and entryName(callGetter(resources, 'GetItemById', itemId)) or nil };
                end
            end
        end
    end
    if readCount == 0 then return fieldResult('unavailable', nil, 'Equipment not loaded.'); end
    return fieldResult(readCount == 16 and 'observed' or 'partial', slots);
end

local function jobPoints(player)
    local records = {};
    local getters = {
        capacity = 'GetCapacityPoints', unspent = 'GetJobPoints',
        spent = 'GetJobPointsSpent', master_level = 'GetJobMasterLevel',
    };
    for id = 1, 22 do
        local values = readValues(player, getters, id);
        if next(values) ~= nil then values.id = id; records[#records + 1] = values; end
    end
    if #records == 0 then return fieldResult('unavailable', nil, 'Job points not loaded.'); end
    return fieldResult('partial', records);
end

local function knownSpells(player, resources)
    if resources == nil then return fieldResult('unavailable', nil, 'Ashita game data not loaded.'); end
    if callGetter(player, 'HasSpellData') ~= true then
        return fieldResult('unloaded', nil, 'Not loaded yet.');
    end
    local records, indexed = {}, 0;
    for id = 1, 1023 do
        local resource = callGetter(resources, 'GetSpellById', id);
        if resource ~= nil then indexed = indexed + 1; end
        if callGetter(player, 'HasSpell', id) == true then
            records[#records + 1] = { id = id, name = resource ~= nil and entryName(resource) or nil };
        end
    end
    if indexed == 0 and #records == 0 then return fieldResult('unavailable', nil, 'Nothing found.'); end
    return fieldResult('partial', records, 'Known spells only.');
end

local function availableWeaponSkills(player)
    if callGetter(player, 'HasAbilityData') ~= true then
        return fieldResult('unloaded', nil, 'Weapon skills not loaded.');
    end
    local records, readable = {}, false;
    for id = 1, 255 do
        local available = callGetter(player, 'HasWeaponSkill', id);
        if type(available) == 'boolean' then readable = true; end
        if available == true then records[#records + 1] = { id = id }; end
    end
    if not readable then return fieldResult('unavailable', nil, 'Weapon skills not loaded.'); end
    return fieldResult('partial', records, 'Weapon skills for the current job and weapon.');
end

local function receiveQuestAndMissionLog(state, data)
    if #data < 0x26 then return; end
    local port = readUnsigned(data, 0x24, 2);
    local activeLog, completedLog = activeQuestPorts[port], completedQuestPorts[port];
    local log = activeLog or completedLog;
    if log ~= nil then
        local pages = activeLog ~= nil and state.quests.active_pages or state.quests.completion_pages;
        pages[tostring(log)] = toHex(data:sub(5, log == 6 and 20 or 36));
    end

    local missions = state.missions;
    if port == 0xFFFF then
        local nation = nationLogs[readUnsigned(data, 0x04, 4)];
        for _, logName in pairs(nationLogs) do missions.current[logName] = nil; end
        if nation then missions.current[nation] = readUnsigned(data, 0x08, 4); end
        missions.current.zilart = readUnsigned(data, 0x0C, 4);
        missions.current.cop = readUnsigned(data, 0x10, 4);
        missions.cop_stage = readUnsigned(data, 0x14, 4);
    elseif port == 0x80 then
        missions.current.toau = readUnsigned(data, 0x18, 4);
        missions.current.wotg = readUnsigned(data, 0x1C, 4);
        state.assault.current = readUnsigned(data, 0x14, 4);
    elseif port == 0xC0 then
        state.assault.completion_page = toHex(data:sub(21, 36));
    elseif completedMissionPorts[port] then
        for index, logName in ipairs(completedMissionPorts[port]) do
            missions.completion_pages[logName] = toHex(data:sub(5 + (index - 1) * 8, 4 + index * 8));
        end
    end
end

local function receiveAutomaton(state, data)
    if #data < 0x58 or data:byte(5) ~= jobIds.puppetmaster or data:byte(6) > 1 then return; end
    state.automatonName = #data >= 0x68 and validPetName(data:sub(0x59, 0x68)) or nil;

    local parts = {};
    local groups = {
        { mask = data:sub(0x19, 0x1C), base = 0x2000, first = 1, last = 6 },
        { mask = data:sub(0x1D, 0x20), base = 0x2020, first = 0, last = 3 },
        { mask = data:sub(0x39, 0x58), base = 0x2100, first = 1, last = 255 },
    };
    for _, group in ipairs(groups) do
        for index = group.first, group.last do
            if hasBit(group.mask, index) then parts[#parts + 1] = group.base + index; end
        end
    end
    if #parts == 0 then return; end

    local slots = {};
    for slot = 1, 12 do
        local attachment = data:byte(0x0A + slot);
        slots[slot] = attachment == 0 and 0 or 0x2100 + attachment;
    end
    state.automaton = {
        parts = parts,
        equipped = { head = 0x2000 + data:byte(9), frame = 0x2000 + data:byte(10), slots = slots },
    };
end

local conquestGuards = {
    [230] = { [32762] = 'sandoria', [32763] = 'sandoria' },
    [231] = { [32762] = 'sandoria', [32759] = 'windurst', [32761] = 'bastok' },
    [234] = { [32761] = 'bastok' }, [235] = { [32761] = 'bastok' }, [236] = { [32761] = 'bastok' },
    [237] = { [32763] = 'sandoria', [32759] = 'windurst' },
    [238] = { [32759] = 'windurst' },
    [240] = { [32759] = 'windurst', [32761] = 'bastok' },
    [241] = { [32759] = 'windurst', [32763] = 'sandoria' },
};

capture.puppetmasterNotice = 'Switch to Puppetmaster once to include your automaton.';
capture.dragoonNotice = 'Call your wyvern once as a main job Dragoon to include its name.';
capture.sharedPetNameNotice = 'Pick your wyvern name on the import page.';

function capture.hasJob(memory, id)
    return (readInteger(callGetter(memory, 'GetPlayer'), 'GetJobLevel', 0, 255, id) or 0) > 0;
end

local function petEntityName(memory, identity, kind, automatonName)
    if identity.entityIndex == nil then return nil; end
    local entity = callGetter(memory, 'GetEntity');
    local index = readInteger(entity, 'GetPetTargetIndex', 1, 4095, identity.entityIndex);
    if index == nil then return nil; end
    local name = validPetName(callGetter(entity, 'GetName', index));
    if name == nil or not eligiblePetNames[kind][name:lower()] then return nil; end
    local other = kind == 'wyvern' and 'automaton' or 'wyvern';
    if eligiblePetNames[other][name:lower()] or (automatonName ~= nil and automatonName:lower() == name:lower()) then
        return nil, true;
    end
    return name;
end

local guardNations = { [0] = 'sandoria', 'bastok', 'windurst' };

local function wyvernName(observed)
    if observed == nil then return nil; end
    local wyvern, automaton = observed.wyvernName, observed.automatonName;
    if wyvern == nil then return nil, observed.wyvernShared; end
    if automaton ~= nil and automaton:lower() == wyvern:lower() then return nil, true; end
    return wyvern;
end

function capture.rememberWyvernName(memory, observed)
    local mainJob = readInteger(callGetter(memory, 'GetPlayer'), 'GetMainJob', 1, 22);
    if observed.character == nil or mainJob ~= jobIds.dragoon then return; end
    local party = callGetter(memory, 'GetParty');
    if callGetter(party, 'GetMemberServerId', 0) ~= observed.character then return; end
    local name, shared = petEntityName(memory, { entityIndex = readInteger(party, 'GetMemberTargetIndex', 0, 4095, 0) },
        'wyvern', observed.automatonName);
    if name ~= nil then
        observed.wyvernName, observed.wyvernShared = name, nil;
    elseif shared then
        observed.wyvernName, observed.wyvernShared = nil, true;
    end
end

local answerWaitSeconds = 15;

local function noteCurrencyRequest(state, now)
    if state.askedAt ~= nil and now - state.askedAt < answerWaitSeconds then return; end
    if state.askedAt ~= nil then state.unanswered = (state.unanswered or 0) + 1; end
    state.askedAt = now;
end

local function currencyAnswer(state, now)
    if state.currenciesAnswered then return nil; end
    local waited = state.askedAt ~= nil and now - state.askedAt or nil;
    local unanswered = (state.unanswered or 0) + (waited ~= nil and waited >= answerWaitSeconds and 1 or 0);
    if unanswered >= 2 then return 'unavailable'; end
    if waited ~= nil and waited < answerWaitSeconds then return 'waiting'; end
    return unanswered == 1 and 'retry' or nil;
end

local bagsQuietSeconds, bagsLongestSeconds = 10, 30;
local longestLoadSeconds = 45;

local function bagsReady(observed, now)
    if observed.bagsLoaded == true then return true; end
    if observed.enteredAt == nil or observed.bagsAt == nil then return false; end
    return now - observed.bagsAt >= bagsQuietSeconds or now - observed.enteredAt >= bagsLongestSeconds;
end

local function gameDataLoaded(memory, observed, now)
    if observed.enteredAt == nil or not bagsReady(observed, now) then return false; end
    local identity = readIdentity(memory);
    if identity == nil then return false; end
    if now - observed.enteredAt >= longestLoadSeconds then return true; end
    local mainJob = readInteger(identity.player, 'GetMainJob', 1, 22);
    return mainJob ~= nil and capture.hasJob(memory, mainJob)
        and callGetter(identity.player, 'HasSpellData') == true;
end

function capture.isZoning(memory, observed, now)
    if observed.zoning and observed.leftZone ~= true and gameDataLoaded(memory, observed, now) then
        observed.zoning = false;
    end
    return observed.zoning == true;
end

local function hasZoneData(player, observed)
    return observed.quests ~= nil
        and next(observed.quests.active_pages) ~= nil
        and next(observed.missions.current) ~= nil
        and next(observed.keyPages) ~= nil
        and callGetter(player, 'HasSpellData') == true;
end

function capture.progress(memory, observed, now)
    local identity = readIdentity(memory);
    if identity == nil then return nil; end
    if observed.character ~= identity.id then observed = {}; end
    local nation = guardNations[callGetter(identity.player, 'GetNation')];
    local name, shared = wyvernName(observed);
    return {
        nation = nation, zone = identity.zone,
        zoned = hasZoneData(identity.player, observed),
        bags = bagsReady(observed, now),
        outposts = nation == nil or observed.conquestGuards ~= nil and observed.conquestGuards[nation] ~= nil,
        puppetmaster = capture.hasJob(memory, jobIds.puppetmaster), automaton = observed.automaton ~= nil,
        dragoon = capture.hasJob(memory, jobIds.dragoon), wyvern = name ~= nil or shared == true,
        currencies = capture.hasRecentBalances(observed, now), currencyAnswer = currencyAnswer(observed, now),
    };
end

local function automatonData(observed, resources, name)
    local automaton = observed and observed.automaton;
    if not automaton then
        return fieldResult('unavailable', name and { name = name } or nil, capture.puppetmasterNotice);
    end

    local parts = {};
    for _, id in ipairs(automaton.parts) do
        parts[#parts + 1] = { id = id, name = entryName(callGetter(resources, 'GetItemById', id)) };
    end
    return fieldResult('observed', { parts = parts, equipped = automaton.equipped, name = name });
end

function capture.noticeSentPacket(state, event, now)
    if event.blocked then return; end
    if npcDealings[event.id] then
        state.balancesAt, state.outdatedReplies = nil, state.pendingReplies;
    elseif event.id == fromPlayer.currenciesRequested then
        noteCurrencyRequest(state, now);
        if state.requestedAt ~= nil and now - state.requestedAt > replyMaxWaitSeconds then
            state.pendingReplies, state.outdatedReplies = 0, 0;
        end
        state.requestedAt, state.pendingReplies = now, (state.pendingReplies or 0) + 1;
    end
end

function capture.rememberFacing(state, event, now)
    local data = event.data;
    if state.character == nil or event.injected or event.blocked or type(data) ~= 'string' or #data ~= 0x20 or
        (event.data_modified ~= nil and event.data_modified ~= data) then return; end
    state.facing, state.facingAt = data:byte(0x15), now;
end

local function forgetCharacter(state)
    state.character, state.appearance, state.loginState = nil, nil, nil;
    state.keyPages, state.quests, state.missions, state.assault, state.merits = nil, nil, nil, nil, nil;
    state.balances, state.balancesAt = nil, nil;
    state.askedAt, state.unanswered, state.currenciesAnswered = nil, 0, false;
    state.homePointTeleports, state.conquestGuards = nil, nil;
    state.automaton, state.automatonName = nil, nil;
    state.wyvernName, state.wyvernShared = nil, nil;
end

local function startCharacter(state, character)
    forgetCharacter(state);
    state.character = character;
    state.keyPages, state.balances, state.assault = {}, {}, {};
    state.quests = { active_pages = {}, completion_pages = {} };
    state.missions = { current = {}, completion_pages = {} };
end

local function receiveZoneEntered(state, data, now)
    local character = readUnsigned(data, 0x04, 4);
    if character == nil or character == 0 then return; end
    if state.character ~= character then startCharacter(state, character); end
    state.loginState = readUnsigned(data, 0x80, 4);
    state.pendingReplies, state.outdatedReplies, state.askedAt = 0, 0, nil;
    state.bagsLoaded, state.enteredAt, state.bagsAt = false, now, now;
    state.zoning, state.leftZone, state.loggedOut = true, false, false;
    state.facing, state.facingAt = nil, nil;

    local face, race = data:byte(0x45, 0x46);
    local sizeFlag = data:byte(0x22);
    if wholeNumberBetween(face, 0, 15) and wholeNumberBetween(race, 1, 8) and sizeFlag ~= nil then
        local sizes = { [1] = 0, [2] = 1, [4] = 2 };
        state.appearance = { race = race, face = face, size = sizes[sizeFlag % 8] };
    end
end

local function receiveZoneLeft(state, data)
    state.facing, state.facingAt = nil, nil;
    local reason = data:byte(5);
    local loggedOut = reason == 1 or reason ~= nil and reason >= 5 and reason <= 9;
    if loggedOut then forgetCharacter(state); end
    state.zoning, state.leftZone, state.loggedOut = not loggedOut, true, loggedOut;
end

local function receiveBagItem(state, _, now)
    state.bagsAt = now;
end

local function receiveBagsLoaded(state, data, now)
    state.bagsAt = now;
    if data:byte(5) == 1 then state.bagsLoaded = true; end
end

local function receiveNpcMenu(state, data)
    if #data < 0x2E then return; end
    local zone, menu = readUnsigned(data, 0x2A, 2), readUnsigned(data, 0x2C, 2);
    local guardNation = conquestGuards[zone] and conquestGuards[zone][menu];
    if guardNation == nil then return; end
    state.conquestGuards = state.conquestGuards or {};
    state.conquestGuards[guardNation] = toHex(data:sub(9, 40));
end

local function receiveKeyItems(state, data)
    local page = readUnsigned(data, 0x84, 2);
    if #data >= 0x88 and page < 8 then state.keyPages[page] = data:sub(5, 68); end
end

local function receiveUnlocks(state, data)
    local homePointTeleports = 0x06;
    if #data >= 24 and readUnsigned(data, 0x04, 2) == homePointTeleports then
        state.homePointTeleports = toHex(data:sub(9, 24));
    end
end

local function receiveMerits(state, data)
    local count = readUnsigned(data, 0x04, 2);
    if count == nil or count < 1 or count > 61 or #data < 8 + count * 4 then return; end
    state.merits = state.merits or {};
    for offset = 8, 8 + (count - 1) * 4, 4 do
        local meritId = readUnsigned(data, offset, 2);
        if meritId > 0 then state.merits[meritId] = data:byte(offset + 4); end
    end
end

local function receiveBalances(state, data, fields, size)
    for offset, currency in pairs(fields) do
        local amount = readUnsigned(data, offset, size);
        if amount ~= nil and amount < 2147483648 then state.balances[currency] = amount; end
    end
end

local function receiveConquestStatus(state, data)
    receiveBalances(state, data, conquestCurrencies, 4);
end

local function receiveCurrencies(state, data, now)
    for _, stored in ipairs(storedBalances) do state.balances[stored] = nil; end
    if #data >= 0x10 then state.balances.conquest_points = nil; end
    receiveBalances(state, data, currencyFields, 4);
    receiveBalances(state, data, storedCurrencyFields, 2);

    state.askedAt, state.unanswered, state.currenciesAnswered = nil, 0, true;
    state.pendingReplies = math.max(0, (state.pendingReplies or 0) - 1);
    if (state.outdatedReplies or 0) > 0 then
        state.outdatedReplies = state.outdatedReplies - 1;
    else
        state.balancesAt = now;
    end
end

local characterHandlers = {
    [fromGame.bagsLoaded] = receiveBagsLoaded,
    [fromGame.bagItemQuantity] = receiveBagItem,
    [fromGame.bagItemBasic] = receiveBagItem,
    [fromGame.bagItemDetails] = receiveBagItem,
    [fromGame.npcMenuOpened] = receiveNpcMenu,
    [fromGame.jobExtras] = receiveAutomaton,
    [fromGame.keyItems] = receiveKeyItems,
    [fromGame.questAndMissionLog] = receiveQuestAndMissionLog,
    [fromGame.conquestStatus] = receiveConquestStatus,
    [fromGame.unlockStatus] = receiveUnlocks,
    [fromGame.merits] = receiveMerits,
    [fromGame.currencies] = receiveCurrencies,
};

function capture.receivePacket(state, event, now)
    local data = event.data;
    if event.injected or event.blocked or type(data) ~= 'string' then return; end
    if event.id == fromGame.zoneEntered then return receiveZoneEntered(state, data, now); end
    if event.id == fromGame.zoneLeft then return receiveZoneLeft(state, data); end
    local handler = characterHandlers[event.id];
    if handler ~= nil and state.character ~= nil then handler(state, data, now); end
end

local gobbiebagQuests = { 27, 28, 29, 30, 74, 75, 93, 94, 123, 124 };

local function quests(observed, inventory)
    local data = {};
    if observed and (next(observed.active_pages) ~= nil or next(observed.completion_pages) ~= nil) then
        data.active_pages = copyTable(observed.active_pages);
        data.completion_pages = copyTable(observed.completion_pages);
    end
    for _, bag in ipairs(inventory.containers or {}) do
        local capacity = bag.capacity;
        if bag.id == 0 and capacity ~= nil and capacity >= 35 and capacity % 5 == 0 then
            local completed = {};
            for part = 1, (capacity - 30) / 5 do completed[part] = gobbiebagQuests[part]; end
            data.inferred_gobbiebag = { inventory_capacity = capacity, completed_quest_ids = completed };
            break;
        end
    end
    if next(data) ~= nil then return fieldResult('partial', data); end
    return fieldResult('unavailable', nil, 'Quests not loaded.');
end

local function missions(observed)
    if observed and (next(observed.current) ~= nil or next(observed.completion_pages) ~= nil) then
        return fieldResult('partial', {
            current = copyTable(observed.current),
            completion_pages = copyTable(observed.completion_pages),
            cop_stage = observed.cop_stage,
        });
    end
    return fieldResult('unavailable', nil, 'Missions not loaded.');
end

local function keyItems(player, resources, pages)
    local records = {};
    for page = 0, 7 do
        local data = pages and pages[page];
        for offset = 0, 511 do
            local id = page * 512 + offset;
            local known;
            if data ~= nil then
                known = hasBit(data, offset);
            elseif pages == nil or next(pages) == nil then
                local value = callGetter(player, 'HasKeyItem', id);
                known = value == true or value == 1;
            end
            if known then
                local name = resourceName(callGetter(resources, 'GetString', 'keyitems.names', id));
                records[#records + 1] = { id = id, name = name };
            end
        end
    end
    if pages ~= nil and next(pages) ~= nil then
        return fieldResult('partial', records, 'Key items from the server.');
    end
    if #records > 0 then return fieldResult('partial', records, 'Key items from Ashita.'); end
    return fieldResult('unloaded', nil, 'Change zones once, then export again.');
end

local function assaultProgress(observed, keyItems)
    local value = copyTable(observed or {});
    local known = {};
    for _, item in ipairs(keyItems.value or {}) do known[item.id] = true; end
    for _, id in ipairs(assaultBadges) do
        if known[id] then
            value.rank_badge_id = id;
            break;
        end
    end
    if next(value) ~= nil then return fieldResult('partial', value); end
end

function capture.readCharacter(memory, source, version, now, resources, observed, slipCatalog, readZoneAddress)
    local identity, problem = readIdentity(memory);
    if identity == nil then return nil, problem; end
    local zoneAddress;
    if readZoneAddress ~= nil then
        zoneAddress = readZoneAddress();
        if zoneAddress == nil then return nil, 'Could not tell which server you are on.'; end
    end
    local homePoints = toHex(callGetter(identity.player, 'GetHomepointMasks'));
    if observed ~= nil and observed.character ~= identity.id then observed = nil; end
    local homePointTeleports = observed and observed.homePointTeleports;
    local guards = observed and observed.conquestGuards;
    local inventory, gil = inventoryData(identity.inventory, resources, slipCatalog);
    local fields = {
        jobs = jobs(identity.player),
        crafts = crafts(identity.player),
        combat_skills = combatSkills(identity.player),
        spells = knownSpells(identity.player, resources),
        weapon_skills = availableWeaponSkills(identity.player),
        experience = currentExperience(identity.player),
        currencies = currencies(identity.player, observed and currentBalances(observed, now)),
        key_items = keyItems(identity.player, resources, observed and observed.keyPages),
        merits = merits(identity.player, observed and observed.merits),
        rank = rank(identity.player),
        profile = profile(memory, identity, observed and observed.appearance),
        equipment = equippedItems(identity.inventory, resources),
        location = location(memory, identity, observed, now),
        job_points = jobPoints(identity.player),
        unlocks = (homePointTeleports ~= nil or homePoints ~= nil or guards ~= nil) and fieldResult('partial', {
            home_point_mask_hex = homePoints, home_point_teleport_hex = homePointTeleports,
            conquest_guard_params_hex = guards and copyTable(guards),
        })
            or fieldResult('unavailable', nil, 'Unlocks not loaded.'),
        missions = missions(observed and observed.missions),
        quests = quests(observed and observed.quests, inventory),
        inventory = inventory,
        gil = gil,
    };
    local mainJob = fields.profile.value and fields.profile.value.main_job;
    for _, job in ipairs(fields.jobs.value or {}) do
        if job.id == jobIds.puppetmaster and job.level > 0 then
            local name = observed and observed.automatonName;
            if name == nil and mainJob == jobIds.puppetmaster then
                name = petEntityName(memory, identity, 'automaton');
            end
            fields.automaton = automatonData(observed, resources, name);
        elseif job.id == jobIds.dragoon and job.level > 0 then
            local name, shared;
            if mainJob == jobIds.dragoon then
                name, shared = petEntityName(memory, identity, 'wyvern', observed and observed.automatonName);
            end
            if name == nil and not shared then name, shared = wyvernName(observed); end
            fields.wyvern = name and fieldResult('observed', { name = name })
                or fieldResult('unavailable', nil, shared and capture.sharedPetNameNotice or capture.dragoonNotice);
        end
    end
    fields.assault = assaultProgress(observed and observed.assault, fields.key_items);
    local later = readIdentity(memory);
    if later == nil or not sameIdentity(identity, later) then
        return nil, 'Your items or zone changed. Try again.';
    end
    if readZoneAddress ~= nil and readZoneAddress() ~= zoneAddress then
        return nil, 'The server changed. Try again.';
    end
    return {
        schema_version = 1,
        exporter_version = version,
        source_id = source,
        source_character = { name = identity.name, id = identity.id },
        captured_at = os.date('!%Y-%m-%dT%H:%M:%SZ', now),
        zone = identity.zone,
        endpoint = zoneAddress ~= nil and { status = 'observed', kind = 'client_zone_address', ip = zoneAddress }
            or { status = 'unknown' },
        fields = fields,
    };
end

return capture;
