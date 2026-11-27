local Clock = {}
local readWall = getTimestampMs
local read
local lastRaw, elapsed

function Clock.reset()
    -- The dedicated server's GameTime clock is backed by System.nanoTime().
    -- The multiplayer client version applies the remote clock offset.
    if isServer() and GameTime and GameTime.getServerTimeMills then
        read = GameTime.getServerTimeMills
    else
        read = readWall
    end
    lastRaw, elapsed = read(), 0
end

function Clock.nowMs()
    local raw = read()
    if raw > lastRaw then elapsed = elapsed + raw - lastRaw end
    lastRaw = raw
    return elapsed
end

Clock.reset()
return Clock
