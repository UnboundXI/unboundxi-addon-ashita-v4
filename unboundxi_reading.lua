local reading = {};

function reading.callGetter(object, getterName, ...)
    if object == nil then return nil; end
    local succeeded, value = pcall(function(target, ...) return target[getterName](target, ...); end, object, ...);
    if succeeded then return value; end
    return nil;
end

function reading.wholeNumberBetween(value, minimum, maximum)
    if type(value) == 'number' and value % 1 == 0 and value >= minimum and value <= maximum then
        return value;
    end
    return nil;
end

function reading.readUnsigned(data, offset, byteCount)
    if #data < offset + byteCount then return nil; end
    local value = 0;
    for index = offset + byteCount, offset + 1, -1 do value = value * 256 + data:byte(index); end
    return value;
end

function reading.toHex(text)
    if type(text) ~= 'string' then return nil; end
    return (text:gsub('.', function(character) return ('%02x'):format(character:byte()); end));
end

return reading;
