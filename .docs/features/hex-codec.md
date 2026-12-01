# Fixed-width hex codec

Use `require "ApocalipseBR_BPLib_Hex"` or access `Hex` on the main BPLib module.

```lua
local Hex = require "ApocalipseBR_BPLib_Hex"
local codec = assert(Hex.compile({
    { name = "position", width = 6 },
    { name = "velocity", width = 2, signed = true },
}))

local payload = assert(codec.pack({ position = 1200, velocity = -3 }))
local body = assert(codec.unpack(payload))
```

The schema sets the order and width of each field. A width is one to six hex digits. Each value is an integer. Unsigned fields are the default, and signed fields use two's complement. The example produces `0004B0FD`.

The compiled codec exposes `size`, the encoded length in ASCII bytes. `pack(body)` validates field ranges and writes uppercase hex. `unpack(payload)` accepts uppercase or lowercase hex and checks the exact payload length. Both return `nil, reason` for invalid input. Consumers choose their own quantization, command identifiers, and transport size limits.
