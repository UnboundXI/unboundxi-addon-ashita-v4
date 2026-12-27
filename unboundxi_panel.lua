local fonts = require('fonts');
local primitives = require('primitives');
local checklist = require('unboundxi_checklist');
local panel = {};

local width, padding, rowHeight, boxSize = 400, 18, 26, 15;
local longestLine = 52;

local colors = {
    background = 0xF0141721,
    accent = 0xFFF5C761,
    track = 0xFF2C3140,
    card = 0xFF1E2230,
    gold = 0xFFF5C761,
    green = 0xFF3DB86B,
    white = 0xFFF2F5FA,
    gray = 0xFFA9B0BE,
    dim = 0xFF717989,
};

local shapes, labels = {}, {};
local shapeCount, labelCount = 0, 0;
local originX, originY = 30, 220;

local function drawShape(x, y, shapeWidth, shapeHeight, color)
    shapeCount = shapeCount + 1;
    local isBackground = shapeCount == 1;
    local shape = shapes[shapeCount];
    if shape == nil then
        shape = primitives.new({ can_focus = isBackground, locked = not isBackground });
        shapes[shapeCount] = shape;
    end
    shape.position_x, shape.position_y = originX + x, originY + y;
    shape.width, shape.height = shapeWidth, shapeHeight;
    shape.color = colors[color];
    shape.visible = true;
end

local function drawLabel(x, y, text, height, color, alignRight)
    labelCount = labelCount + 1;
    local label = labels[labelCount];
    if label == nil then
        label = fonts.new({ font_family = 'Segoe UI', can_focus = false, locked = true });
        labels[labelCount] = label;
    end
    label.font_height = height;
    label.right_justified = alignRight == true;
    label.position_x, label.position_y = originX + x, originY + y;
    label.color = colors[color];
    label.text = text;
    label.visible = true;
end

local function wrap(text)
    local lines, line = {}, '';
    for word in text:gmatch('%S+') do
        if line ~= '' and #line + #word + 1 > longestLine then
            lines[#lines + 1], line = line, '';
        end
        line = line == '' and word or line .. ' ' .. word;
    end
    lines[#lines + 1] = line;
    return lines;
end

local function drawTick(x, y)
    local heights = { 6, 7, 8, 9, 8, 7, 6, 5, 4 };
    for column, height in ipairs(heights) do drawShape(x + 2 + column, y + height - 1, 1, 3, 'white'); end
end

local function drawBox(x, y, item, isNext)
    if item.done then
        drawShape(x, y, boxSize, boxSize, 'green');
        drawTick(x, y);
    else
        drawShape(x, y, boxSize, boxSize, isNext and 'gold' or 'dim');
        drawShape(x + 2, y + 2, boxSize - 4, boxSize - 4, 'background');
    end
end

local function drawHeader(summary)
    local barWidth = width - padding * 2;
    drawLabel(padding, 14, 'Bring your character to UnboundXI', 12, 'white');
    drawLabel(width - padding, 15, ('%d / %d'):format(summary.done, summary.total), 11, 'gold', true);
    drawShape(padding, 45, barWidth, 5, 'track');
    if summary.done > 0 then drawShape(padding, 45, barWidth * summary.done / summary.total, 5, 'green'); end
end

local function drawRow(y, item, isNext)
    drawBox(padding, y + 3, item, isNext);
    local color = item.done and 'dim' or isNext and 'white' or 'gray';
    drawLabel(padding + boxSize + 10, y, item.label, 11, color);
    if item.optional then drawLabel(width - padding, y + 2, 'optional', 9, 'dim', true); end
end

local function drawCard(y, card)
    drawShape(padding, y, width - padding * 2, card.height, 'card');
    drawShape(padding, y, 3, card.height, card.color);
    drawLabel(padding + 14, y + 7, card.title, 9, card.color);
    for index, line in ipairs(card.lines) do
        drawLabel(padding + 14, y + 5 + index * 19, line, 11, 'white');
    end
end

local function hideUnused()
    for index = shapeCount + 1, #shapes do shapes[index].visible = false; end
    for index = labelCount + 1, #labels do labels[index].visible = false; end
end

function panel.show(items)
    local summary = checklist.summary(items);
    local cards = checklist.cards(summary);
    local cardsTop = 62 + #items * rowHeight + 8;
    local height = cardsTop + padding - 8;
    for _, card in ipairs(cards) do
        card.lines = wrap(card.text);
        card.height = 34 + #card.lines * 19;
        height = height + card.height + 8;
    end

    if shapes[1] ~= nil then originX, originY = shapes[1].position_x, shapes[1].position_y; end
    shapeCount, labelCount = 0, 0;
    drawShape(0, 0, width, height, 'background');
    drawShape(0, 0, width, 3, 'accent');
    drawHeader(summary);
    for index, item in ipairs(items) do
        drawRow(62 + (index - 1) * rowHeight, item, item == summary.nextItem);
    end
    local top = cardsTop;
    for _, card in ipairs(cards) do
        drawCard(top, card);
        top = top + card.height + 8;
    end
    hideUnused();
end

function panel.hide()
    shapeCount, labelCount = 0, 0;
    hideUnused();
end

function panel.destroy()
    for _, shape in ipairs(shapes) do shape:destroy(); end
    for _, label in ipairs(labels) do label:destroy(); end
    shapes, labels = {}, {};
end

return panel;
