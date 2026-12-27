addon.name = 'unboundxi';
addon.author = 'UnboundXI';
addon.version = '0.2.25';
addon.desc = 'Bring your character to UnboundXI.';

require('common');

local chat = require('chat');
local json = require('json');
local backup = require('unboundxi_backup');
local capture = require('unboundxi_capture');
local checklist = require('unboundxi_checklist');
local endpoint = require('unboundxi_endpoint');
local flow = require('unboundxi_flow');
local packets = require('unboundxi_packets');
local panel = require('unboundxi_panel');
local slipCatalog = require('unboundxi_slips');
local transport = require('unboundxi_transport');
local configured, settings = pcall(require, 'unboundxi_settings');
if not configured or type(settings) ~= 'table' then settings = {}; end

local requireVerifiedSource = settings.requireVerifiedSource ~= false;
local source;
local readZoneAddress;
if requireVerifiedSource then
    readZoneAddress = endpoint.current(ashita.memory);
else
    source = settings.source or 'unboundxi-test';
end
local confirmed;
local checklistShown = settings.allowCapture == true;
local checklistTime;
local observed = {};
local backupState = {};

local function message(text)
    if text ~= nil then print('[UnboundXI] ' .. text); end
end

local transfer = flow.new({
    transport = transport,
    json = json,
    notify = message,
    complete = function() checklistShown = false; end,
    origin = settings.origin or 'https://www.unboundxi.net',
    requireVerifiedSource = requireVerifiedSource,
});

local function requestInProgress()
    return transfer:isActive();
end

local function help()
    if settings.allowCapture then
        message('/unbound export | Bring your character to UnboundXI.');
        message('/unbound backup | Save a copy of your character on this PC. Nothing is uploaded.');
        message('/unbound checklist | Show or hide the checklist.');
    end
    message('/unbound cancel | Stop an upload.');
end

local function currentItems()
    local memory, now = AshitaCore:GetMemoryManager(), os.time();
    if capture.isZoning(memory, observed, now) then return nil; end
    local succeeded, items = pcall(checklist.items, memory, observed, now);
    return succeeded and items or nil;
end

local steadyItems;

local function refreshChecklist()
    local time = os.time();
    if time == checklistTime then return; end
    checklistTime = time;
    local memory = AshitaCore:GetMemoryManager();
    pcall(capture.rememberWyvernName, memory, observed);
    local succeeded, items = pcall(checklist.steadyItems, memory, observed, time, steadyItems);
    if succeeded then steadyItems = items; end
    items = checklistShown and steadyItems or nil;
    if items ~= nil then pcall(panel.show, items); else panel.hide(); end
end

local function takeCapture()
    if not settings.allowCapture then return nil, 'Export is turned off.'; end
    if requestInProgress() then return nil, 'An upload is already running.'; end
    local succeeded, snapshot, problem = pcall(capture.readCharacter, AshitaCore:GetMemoryManager(), source,
        addon.version, os.time(), AshitaCore:GetResourceManager(), observed, slipCatalog, readZoneAddress);
    if not succeeded then return nil, 'Could not read your character. Try again.'; end
    return snapshot, problem;
end

local function reviewExport()
    local items = currentItems();
    if items == nil then
        message('Finish zoning, then type /unbound export again.');
        return false;
    end
    local ready, lines, confirmation = checklist.review(items, confirmed, os.time());
    for _, line in ipairs(lines) do message(line); end
    if not ready then
        confirmed = confirmation;
        checklistShown = true;
    end
    return ready;
end

local function exportCharacter()
    if not settings.allowCapture then return message('Export is turned off.'); end
    if transfer:canRetry(observed.character) then
        local succeeded, result = transfer:retry();
        return message(succeeded and 'Sending the same character again.' or result);
    end
    if transfer:isActive() and transfer.active.kind == 'retry' then transfer:finish(); end
    if requestInProgress() then return message('An upload is already running.'); end
    if not reviewExport() then return; end
    confirmed = nil;
    local snapshot, problem = takeCapture();
    if snapshot == nil then return message(problem); end
    local succeeded, result = transfer:begin(snapshot);
    message(succeeded and 'Your character is being sent. Your browser will open in a moment.' or result);
end

local function saveBackup()
    if not settings.allowCapture then return message('Export is turned off.'); end
    local memory = AshitaCore:GetMemoryManager();
    if capture.isZoning(memory, observed, os.time()) then
        return message('Finish zoning, then type /unbound backup again.');
    end
    local succeeded, snapshot, problem = pcall(capture.readCharacter, memory, 'backup', addon.version, os.time(),
        AshitaCore:GetResourceManager(), observed, slipCatalog);
    if not succeeded then return message('Could not read your character. Try again.'); end
    if snapshot == nil then return message(problem); end
    local built, document, count = pcall(backup.build, memory, snapshot, observed, backupState);
    if not built then return message('Could not make the backup.'); end
    local root = AshitaCore:GetInstallPath():gsub('[\\/]+$', '') .. '\\config';
    local path, problem = backup.save(document, { root, root .. '\\unboundxi', root .. '\\unboundxi\\backups' },
        ashita.fs.create_directory, json.encode, os.time());
    if path == nil then return message(problem); end
    message(('Backup of %s saved on this PC with %d item stacks. Nothing was uploaded.')
        :format(document.character.name, count));
    message(path);
    for _, part in ipairs(document.not_captured) do message('Not in this backup: ' .. part .. '.'); end
end

local commands = {
    export = exportCharacter,
    backup = saveBackup,
    checklist = function()
        checklistShown, checklistTime = not checklistShown, nil;
    end,
    cancel = function()
        confirmed = nil;
        transfer:finish('Export canceled.');
    end,
};

ashita.events.register('command', 'unboundxi_command', function(event)
    local args = event.command:args();
    local prefix = args[1] and args[1]:lower();
    if prefix ~= '/unbound' and prefix ~= '/unboundxi' then return; end
    event.blocked = true;
    local name = args[2] and args[2]:lower() or 'help';
    local command = commands[name] or help;
    command();
end);

if settings.allowCapture then
    ashita.events.register('load', 'unboundxi_zone_notice', function()
        print(chat.warning('[UnboundXI] Follow the checklist on your screen, then type /unbound export.'));
    end);
    ashita.events.register('packet_in', 'unboundxi_character_data', function(event)
        local character = observed.character;
        capture.receivePacket(observed, event, os.time());
        backup.receivePacket(backupState, event, observed.character);
        if character ~= nil and character ~= observed.character then confirmed = nil; end
    end);
    ashita.events.register('packet_out', 'unboundxi_player_facing', function(event)
        capture.noticeSentPacket(observed, event, os.time());
        if event.id == packets.fromPlayer.position then capture.rememberFacing(observed, event, os.time()); end
    end);
end

ashita.events.register('d3d_present', 'unboundxi_transfer', function()
    if settings.allowCapture then refreshChecklist(); end
    if not transfer:isActive() then return; end
    local succeeded = pcall(transfer.update, transfer);
    if not succeeded then transfer:finish('The export failed.'); end
end);

ashita.events.register('unload', 'unboundxi_cleanup', function()
    transfer:finish();
    pcall(panel.destroy);
end);
