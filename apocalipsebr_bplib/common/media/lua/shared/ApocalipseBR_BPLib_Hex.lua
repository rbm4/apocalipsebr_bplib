local Hex = {}
local MAX_WIDTH = 6

-- A schema lists fields in wire order. Width is the number of ASCII hex digits.
function Hex.compile(schema)
    if type(schema) ~= "table" or #schema == 0 then return nil, "invalid_schema" end

    local length, fields, formats, seen = 0, {}, {}, {}
    for index = 1, #schema do
        local field = schema[index]
        if type(field) ~= "table" or type(field.name) ~= "string" or field.name == "" or seen[field.name]
                or type(field.width) ~= "number" or field.width ~= math.floor(field.width)
                or field.width < 1 or field.width > MAX_WIDTH
                or (field.signed ~= nil and type(field.signed) ~= "boolean") then
            return nil, "invalid_schema"
        end

        local modulus = 16 ^ field.width
        local minimum = field.signed and -modulus / 2 or 0
        fields[index] = {
            name = field.name, first = length + 1, last = length + field.width,
            minimum = minimum, maximum = modulus + minimum - 1, modulus = modulus,
        }
        formats[index] = "%0" .. field.width .. "X"
        seen[field.name] = true
        length = length + field.width
    end
    local format = table.concat(formats)

    return {
        size = length,
        pack = function(body)
            if type(body) ~= "table" then return nil, "invalid_body" end
            local values = {}
            for index = 1, #fields do
                local field = fields[index]
                local value = body[field.name]
                if type(value) ~= "number" or value < field.minimum or value > field.maximum
                        or value ~= math.floor(value) then
                    return nil, "invalid_field", field.name
                end
                values[index] = value < 0 and value + field.modulus or value
            end
            return string.format(format, unpack(values))
        end,
        unpack = function(payload)
            if type(payload) ~= "string" or #payload ~= length or string.find(payload, "[^0-9A-Fa-f]") then
                return nil, "invalid_payload"
            end

            local body = {}
            for index = 1, #fields do
                local field = fields[index]
                local value = tonumber(string.sub(payload, field.first, field.last), 16)
                body[field.name] = value > field.maximum and value - field.modulus or value
            end
            return body
        end,
    }
end

return Hex
