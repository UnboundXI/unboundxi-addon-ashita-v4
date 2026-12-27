local japanese = '\131\137\131\147';
local broken = setmetatable({}, { __index = function() error('Name is not readable.'); end });

local cases = {
    { default = 'Default name', japanese = japanese, english = 'English name', expected = 'Default name' },
    { japanese = japanese, english = 'English name', expected = 'English name' },
    { default = '', japanese = japanese, english = 'English name', expected = 'English name' },
    { default = '\0', japanese = japanese, english = 'English name\0', expected = 'English name' },
    { default = japanese, japanese = japanese, english = 'English name', expected = 'English name' },
    { default = 'Only name', expected = 'Only name' },
    { japanese = 'Wrong name' },
    { default = '', japanese = japanese, english = '' },
    { default = japanese, japanese = japanese, english = japanese },
    { unreadable = true },
    {},
};

return function(readFields)
    for number, case in ipairs(cases) do
        local fields = readFields(case.unreadable and broken or nil, case);
        local function check(where, record)
            assert(record ~= nil, ('case %d: %s is missing'):format(number, where));
            assert(record.name == case.expected,
                ('case %d: %s is named %s'):format(number, where, tostring(record.name)));
        end
        assert(#fields.inventory.value >= 4);
        for _, item in ipairs(fields.inventory.value) do check('inventory item ' .. item.id, item); end
        check('slip item', { name = (fields.inventory.slip_item_names or {})['16084'] });
        check('equipment', fields.equipment.value[1]);
        check('spell', fields.spells.value[1]);
        assert(#fields.automaton.value.parts == 5);
        for _, part in ipairs(fields.automaton.value.parts) do check('automaton part ' .. part.id, part); end
    end
end;
