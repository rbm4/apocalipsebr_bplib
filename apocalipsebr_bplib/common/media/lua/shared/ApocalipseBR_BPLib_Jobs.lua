local Scheduler = require "ApocalipseBR_BPLib_Scheduler"
local Jobs = {}

local CLOCK_CHECK_INTERVAL = 16
local MAX_UNITS_PER_RESUME = 128

local function defer(owner, callback, ...)
    assert(type(callback) == "function", "expected a deferred function")
    local args, count = { ... }, select("#", ...)
    return Scheduler.enqueue(function()
        callback(unpack(args, 1, count))
        return true
    end, owner, "Jobs.defer")
end

local function start(owner, step, state)
    assert(type(step) == "function", "expected a job step")
    return Scheduler.enqueue(function()
        local done = step(state, Scheduler.overBudget)
        assert(type(done) == "boolean", "a job step must return true (done) or false (pending)")
        return done
    end, owner, "Jobs.start")
end

function Jobs.yieldingStep(step, state)
    assert(type(step) == "function", "expected a job step")
    local job = coroutine.create(function()
        local units = 0
        while true do
            -- Kahlua can fail when an error escapes a resumed coroutine.
            -- Contain the unit's errors, then yield outside the protected call.
            local ok, done = pcall(step, state)
            if not ok then return false, done end
            if type(done) ~= "boolean" then return false, "a job step must return true (done) or false (pending)" end
            if done then return true end

            units = units + 1
            if units >= MAX_UNITS_PER_RESUME
                or (units % CLOCK_CHECK_INTERVAL == 0 and Scheduler.overBudget()) then
                coroutine.yield()
                units = 0
            end
        end
    end)
    return function()
        local ok, done, reason = coroutine.resume(job)
        if not ok then error(done, 0) end
        if coroutine.status(job) ~= "dead" then return false end
        if not done then error(reason, 0) end
        return true
    end
end

local function yielding(owner, step, state)
    return Scheduler.enqueue(Jobs.yieldingStep(step, state), owner, "Jobs.yielding")
end

function Jobs.defer(callback, ...) return defer(nil, callback, ...) end
function Jobs.start(step, state) return start(nil, step, state) end
function Jobs.yielding(step, state) return yielding(nil, step, state) end

function Jobs.forMod(owner)
    Scheduler.checkOwner(owner)
    return {
        defer = function(callback, ...) return defer(owner, callback, ...) end,
        start = function(step, state) return start(owner, step, state) end,
        yielding = function(step, state) return yielding(owner, step, state) end,
    }
end

Jobs.cancel = Scheduler.cancel
-- A resumable command can use this at a safe boundary and return its next step.
Jobs.checkpoint = Scheduler.overBudget
Jobs.setTickBudget = Scheduler.setTickBudget
return Jobs

