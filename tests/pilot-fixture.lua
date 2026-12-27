local fixture = {};

function fixture.memory(options)
    options = options or {};
    local state = { zone = 230, inventoryCounter = 12 };
    local party = {
        GetMemberName = function() return 'Wayfarer\0'; end,
        GetMemberServerId = function() return 1234567; end,
        GetMemberTargetIndex = function() return 3; end,
        GetMemberZone = function() return state.zone; end,
        GetMemberIsActive = function() return 1; end,
    };
    local player = {
        GetLoginStatus = function() return options.loginStatus or 2; end,
        GetIsZoning = function() return options.zoning or 0; end,
        GetDataLoadedFlags = function() return 255; end,
        GetJobLevel = function(_, id)
            if options.jobsEmpty then return 0; end
            return id == 18 and (options.puppetmasterLevel or 0) or id == 14 and (options.dragoonLevel or 0)
                or id == 1 and 75 or id == 2 and 37 or 0;
        end,
        GetCraftSkill = function(_, id)
            return {
                GetSkill = function() return id == 0 and 45 or id == 1 and 12 or 0; end,
                GetRank = function() return id == 0 and 4 or 0; end,
            };
        end,
        GetCombatSkill = function(_, id)
            return { GetSkill = function() return id == 5 and 178 or 0; end };
        end,
        GetMainJob = function() return options.mainJob or 1; end,
        GetMainJobLevel = function() return 75; end,
        GetSubJob = function() return options.subJob or 2; end,
        GetSubJobLevel = function() return 37; end,
        GetHomepoint = function() return 244; end,
        GetExpCurrent = function() return 1100; end,
        GetExpNeeded = function() return 44000; end,
        GetUnityPoints = function() return 0; end,
        GetMeritPoints = function() return 3; end,
        GetNation = function() return 2; end,
        GetRank = function() return 5; end,
        HasAbilityData = function() return true; end,
        HasSpellData = function() return options.spellsReady ~= false; end,
        HasWeaponSkill = function(_, id) return id == 9 or id == 45; end,
        HasSpell = function(_, id) return id == 4; end,
        HasKeyItem = function(_, id) return id == 284; end,
    };
    local inventory = {
        GetContainerUpdateCounter = function() return state.inventoryCounter; end,
        GetContainerUpdateFlags = function() return 7; end,
        GetContainerCountMax = function(_, container) return container == 0 and (options.inventoryCapacity or 3) or container == 1 and 2 or 0; end,
        GetEquippedItem = function(_, slot) return { Index = slot == 0 and 257 or 0 }; end,
        GetContainerItem = function(_, container, slot)
            if options.changeInventory then state.inventoryCounter = state.inventoryCounter + 1; end
            if container == 0 and slot == 0 and not options.unknownGil then return { Id = 65535, Count = 0 }; end
            if container == 0 and slot == 1 then return { Id = 4096, Count = 12 }; end
            if container == 0 and slot == 2 then return { Id = 4096, Count = 7 }; end
            if container == 0 and slot == 3 and options.storageSlip then
                return { Id = 29312, Count = 1, Extra = string.char(1) .. string.rep('\0', 27) };
            end
            if container == 1 and slot == 1 then return { Id = 16645, Count = 1 }; end
            return { Id = 0, Count = 0 };
        end,
    };
    return {
        GetPlayer = function() return player; end,
        GetParty = function() return party; end,
        GetInventory = function() return inventory; end,
        GetEntity = function() return {
            GetServerId = function() return 1234567; end,
            GetLocalPositionX = function() return -18.25; end,
            GetLocalPositionZ = function() return 1.5; end,
            GetLocalPositionY = function() return 33.75; end,
            GetLocalPositionYaw = function() return -math.pi / 2; end,
            GetPetTargetIndex = function(_, index) return options.petName and index == 3 and 9 or 0; end,
            GetName = function(_, index) return index == 9 and options.petName or nil; end,
        }; end,
    };
end

function fixture.resources()
    return {
        GetSpellById = function(_, id) if id == 4 or id == 5 then return { Id = id }; end end,
        GetItemById = function(_, id)
            if id == 29312 then return { Name = { 'Storage Slip 01' } }; end
            if id == 16645 then return { Name = { 'Darksteel Axe' } }; end
            if id == 16084 then return { Name = { "Ares' Mask" } }; end
            if id == 8449 then return { Name = { 'Strobe' } }; end
        end,
        GetString = function(_, name, id)
            if name == 'keyitems.names' and id == 284 then return 'Fixture key item'; end
        end,
    };
end

return fixture;
