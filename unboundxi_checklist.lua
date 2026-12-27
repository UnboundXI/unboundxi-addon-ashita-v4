local capture = require('unboundxi_capture');
local nearestGuard = require('unboundxi_guards');
local checklist = {};

checklist.confirmSeconds = 60;

local currencyHints = {
    waiting = 'Waiting for the server to send your currencies.',
    retry = 'No answer from the server. Open Status, then Currencies once more.',
};

function checklist.items(memory, observed, now)
    local status = capture.progress(memory, observed, now);
    if status == nil then return nil; end
    local items = {
        { id = 'zone', label = 'Items, quests, missions, key items and spells', done = status.zoned and status.bags,
            hint = 'Change zones once.' },
        { id = 'outposts', label = 'Outpost warps', done = status.outposts,
            hint = ('Talk to %s.'):format(nearestGuard(status.nation, status.zone)) },
    };
    if status.puppetmaster then
        items[#items + 1] = { id = 'automaton', label = 'Automaton', done = status.automaton, optional = true,
            hint = 'Switch your main or support job to Puppetmaster once.' };
    end
    if status.dragoon then
        items[#items + 1] = { id = 'wyvern', label = 'Wyvern name', done = status.wyvern, optional = true,
            hint = 'Switch your main job to Dragoon and call your wyvern once.' };
    end
    local unavailable = status.currencyAnswer == 'unavailable' and not status.currencies;
    items[#items + 1] = { id = 'currencies', done = status.currencies or unavailable,
        label = unavailable and 'Currencies (not available on this server)' or 'Currencies',
        hint = currencyHints[status.currencyAnswer]
            or 'Open the main menu, choose Status, then Currencies. Do this last.' };
    return items;
end

function checklist.steadyItems(memory, observed, now, previousItems)
    if observed.loggedOut then return nil; end
    if capture.isZoning(memory, observed, now) then return previousItems; end
    return checklist.items(memory, observed, now) or previousItems;
end

function checklist.missing(items)
    local missing, blocked = {}, false;
    for _, item in ipairs(items) do
        if not item.done then
            missing[#missing + 1] = item;
            blocked = blocked or not item.optional;
        end
    end
    return missing, blocked;
end

local function covers(confirmed, missing, now)
    if confirmed == nil or now > confirmed.expires then return false; end
    for _, item in ipairs(missing) do
        if not confirmed.ids[item.id] then return false; end
    end
    return true;
end

function checklist.summary(items)
    local summary = { done = 0, total = #items };
    for _, item in ipairs(items) do
        if item.done then
            summary.done = summary.done + 1;
        elseif item.optional then
            summary.optionalItem = summary.optionalItem or item;
        else
            summary.nextItem = summary.nextItem or item;
        end
    end
    return summary;
end

function checklist.cards(summary)
    local cards = {};
    local nextItem, optionalItem = summary.nextItem, summary.optionalItem;
    if optionalItem ~= nil and (nextItem == nil or nextItem.id == 'currencies') then
        cards[1] = { title = 'Optional', text = optionalItem.hint, color = 'gray' };
    end
    if nextItem ~= nil then
        cards[#cards + 1] = { title = 'Next step', text = nextItem.hint, color = 'gold' };
    else
        cards[#cards + 1] = { title = 'Ready!', text = 'Type /unbound export', color = 'green' };
    end
    return cards;
end

function checklist.review(items, confirmed, now)
    local missing, blocked = checklist.missing(items);
    if #missing == 0 or not blocked and covers(confirmed, missing, now) then return true, {}; end
    local ids, lines = {}, { blocked and 'Not ready yet. Still needed:' or 'Optional, still missing:' };
    for _, item in ipairs(missing) do
        if not blocked or not item.optional then
            ids[item.id] = true;
            lines[#lines + 1] = ('- %s: %s'):format(item.label, item.hint);
        end
    end
    if blocked then return false, lines; end
    lines[#lines + 1] = ('To export without them, type /unbound export again within %d seconds. '
        .. 'You can only import a character once.'):format(checklist.confirmSeconds);
    return false, lines, { ids = ids, expires = now + checklist.confirmSeconds };
end

return checklist;
