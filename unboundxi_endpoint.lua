local wholeNumberBetween = require('unboundxi_reading').wholeNumberBetween;
local endpoint = {};

local moduleName = 'FFXiMain.dll';
local zoneAddressPattern = '8B0D????????8D04808B8481????????C3';
endpoint.moduleName = moduleName;
endpoint.zoneAddressPattern = zoneAddressPattern;
local addressLimit = 4294967291;

function endpoint.valid(ip)
    if type(ip) ~= 'string' or #ip > 15 then return false; end
    local octets = { ip:match('^(%d+)%.(%d+)%.(%d+)%.(%d+)$') };
    if #octets ~= 4 then return false; end
    for _, octet in ipairs(octets) do
        if #octet > 3 or #octet > 1 and octet:sub(1, 1) == '0' or tonumber(octet) > 255 then return false; end
    end
    local firstOctet = tonumber(octets[1]);
    return firstOctet >= 1 and firstOctet <= 223;
end

function endpoint.reader(memory, readWord)
    local instruction;
    return function()
        if instruction == nil then
            local base = wholeNumberBetween(memory.get_base(moduleName), 65536, addressLimit);
            local bytes = wholeNumberBetween(memory.get_size(moduleName), 17, addressLimit);
            if base == nil or bytes == nil or base + bytes > 4294967296 then return nil; end
            local match = wholeNumberBetween(memory.find(moduleName, 0, zoneAddressPattern, 0, 0),
                base, base + bytes - 17);
            if match == nil then return nil; end
            instruction = match;
        end
        local global = wholeNumberBetween(readWord(instruction + 2), 65536, addressLimit);
        local current = global and wholeNumberBetween(readWord(global), 65536, addressLimit);
        local value = current and wholeNumberBetween(readWord(current), 1, 4294967295);
        if value == nil then return nil; end
        local ip = ('%d.%d.%d.%d'):format(value % 256, math.floor(value / 256) % 256,
            math.floor(value / 65536) % 256, math.floor(value / 16777216));
        if endpoint.valid(ip) then return ip; end
    end;
end

local function createReader(memory)
    if type(memory) ~= 'table' then return nil; end
    local ffi = require('ffi');
    if ffi.os ~= 'Windows' or not ffi.abi('32bit') then return nil; end
    ffi.cdef[[
        void* __stdcall GetCurrentProcess(void);
        int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);
    ]];
    local kernel = ffi.load('kernel32');
    local currentProcess = kernel.GetCurrentProcess();
    local result = ffi.new('uint32_t[1]');
    local count = ffi.new('size_t[1]');
    return endpoint.reader(memory, function(address)
        count[0] = 0;
        if kernel.ReadProcessMemory(currentProcess, ffi.cast('const void*', address), result, 4, count) == 0
            or count[0] ~= 4 then return nil; end
        return tonumber(result[0]);
    end);
end

function endpoint.current(memory, readWord)
    local succeeded, read;
    if readWord ~= nil then
        succeeded, read = pcall(endpoint.reader, memory, readWord);
    else
        succeeded, read = pcall(createReader, memory);
    end
    if not succeeded or read == nil then return function() return nil; end; end
    return function()
        local success, ip = pcall(read);
        if success then return ip; end
    end;
end

return endpoint;
