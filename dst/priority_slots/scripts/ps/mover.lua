-- Moves items along a chain of locations.
-- path = { A, B, C }: the item from A goes to B, from B to C. The last location is empty or A again.
-- Fast mode sends all actions in one frame, slow mode waits for the server after each one.
local G = GLOBAL
local C = PS.containers

local STEP_TIMEOUT = 3    -- seconds to wait for the server to answer one action
local MAX_BURST = 15      -- actions in a row without waiting; the game drops more than 20 per tick

PS.mover = {}
local M = PS.mover
local job = nil

local function guid(item)
    return item ~= nil and item.GUID or nil
end

-- Checks the chain against a snapshot before the first action: the server refuses swaps silently,
-- and a refusal halfway would leave an item on the cursor.
local function plan(path)
    if #path < 2 then
        return nil, "path is too short"
    end
    if C.cursor() ~= nil then
        return nil, "cursor is not empty"
    end
    local inventory = C.inventory()
    if inventory == nil or not inventory:IsVisible() then
        return nil, "inventory is not available"
    end

    local state, seen, items = {}, {}, {}
    for i, loc in ipairs(path) do
        local container = C.get(loc.box)
        if container == nil then
            return nil, C.name(loc) .. " container is not available"
        elseif loc.slot < 1 or loc.slot > container:GetNumSlots() then
            return nil, C.name(loc) .. " does not exist"
        end
        local name = C.name(loc)
        if seen[name] and not (i == #path and name == C.name(path[1])) then
            return nil, name .. " is used twice"
        end
        seen[name] = true
        state[name] = C.item(loc)
    end

    local held = state[C.name(path[1])]
    if held == nil then
        return nil, C.name(path[1]) .. " is empty"
    elseif held.replica.inventoryitem:IsLockedInSlot() then
        return nil, C.name(path[1]) .. " is locked"
    end
    state[C.name(path[1])] = nil

    local ops = { { kind = "take", loc = path[1], slot_before = held.GUID, cursor_after = held.GUID } }
    for i = 2, #path do
        local loc = path[i]
        local name, container, target = C.name(loc), C.get(loc.box), state[C.name(loc)]
        local stackable = held.replica.stackable

        -- An item that cannot go into containers would be dropped on the ground by the server.
        if not held.replica.inventoryitem:CanGoInContainer() or not container:CanTakeItemInSlot(held, loc.slot) then
            return nil, PS.describe(held) .. " cannot go to " .. name
        elseif stackable ~= nil and stackable:IsOverStacked() then
            return nil, PS.describe(held) .. " is overstacked"
        elseif stackable ~= nil and stackable:IsStack() and not container:AcceptsStacks() then
            return nil, name .. " does not accept stacks"
        elseif i < #path and target == nil then
            return nil, name .. " is empty in the middle of the path"
        elseif i == #path and target ~= nil then
            return nil, name .. " is occupied at the end of the path"
        elseif target ~= nil and target.replica.stackable ~= nil and target.replica.stackable:CanStackWith(held) then
            return nil, name .. " holds the same item"
        end

        ops[i] = {
            kind = target ~= nil and "swap" or "put",
            loc = loc,
            cursor_before = held.GUID,
            slot_before = guid(target),
            cursor_after = guid(target),
        }
        items[held.GUID] = true
        state[name] = held
        held = target
    end

    local expected = {}
    for _, loc in ipairs(path) do
        expected[C.name(loc)] = { loc = loc, guid = guid(state[C.name(loc)]) }
    end
    return { ops = ops, expected = expected, items = items }
end

local function matches_expected()
    for _, entry in pairs(job.expected) do
        if guid(C.item(entry.loc)) ~= entry.guid then
            return false
        end
    end
    return C.cursor() == nil
end

local function finish(ok, reason)
    local finished = job
    job = nil
    if finished.task ~= nil then
        finished.task:Cancel()
    end

    -- Return our own item from the cursor; leave alone whatever the player took.
    local cursor = C.cursor()
    if not ok and cursor ~= nil and finished.items[cursor.GUID] then
        C.inventory():ReturnActiveItem()
    end

    local result = {
        ok = ok,
        reason = reason,
        mode = finished.fast and "fast" or "slow",
        waited = finished.waited,
        time = G.GetTime() - finished.started,
        cursor_flashes = finished.cursor_flashes,
        ops = #finished.ops,
        expected = finished.expected,
    }
    PS.log("move", ok and "OK" or "FAILED", "mode=" .. result.mode, "ops=" .. result.ops,
        "time=" .. string.format("%.3f", result.time), "waits=" .. result.waited,
        "cursor_flashes=" .. result.cursor_flashes, reason or "")
    if finished.callback ~= nil then
        finished.callback(result)
    end
end

local pump

local function wait()
    job.task = G.ThePlayer:DoTaskInTime(0, function()
        local current = job
        if current == nil then
            return
        end
        current.task = nil
        local ok, err = G.pcall(pump)
        if not ok then
            PS.log("ERROR in mover", err)
            if job == current then
                finish(false, "error")
            end
        end
    end)
end

local function perform(op)
    local container = C.get(op.loc.box)
    if op.kind == "take" then
        container:TakeActiveItemFromAllOfSlot(op.loc.slot)
    elseif op.kind == "swap" then
        container:SwapActiveItemWithSlot(op.loc.slot)
    else
        container:PutAllOfActiveItemInSlot(op.loc.slot)
    end
end

function pump()
    while job.index <= #job.ops do
        local op = job.ops[job.index]
        if C.get(op.loc.box) == nil then
            return finish(false, "container disappeared")
        end

        if C.busy(op.loc.box) then
            local released = job.fast and job.burst > 0 and job.burst < MAX_BURST and C.release(op.loc.box)
            if not released then
                if G.GetTime() > job.deadline then
                    return finish(false, "timeout before step " .. job.index)
                end
                job.burst = 0
                job.waited = job.waited + 1
                return wait()
            end
        end

        if guid(C.cursor()) ~= op.cursor_before or guid(C.item(op.loc)) ~= op.slot_before then
            return finish(false, "unexpected state before step " .. job.index)
        end
        perform(op)
        if guid(C.cursor()) ~= op.cursor_after then
            return finish(false, "step " .. job.index .. " was refused")
        end
        job.index = job.index + 1
        job.burst = job.burst + 1
        job.deadline = G.GetTime() + STEP_TIMEOUT
    end

    -- The client already shows the result, but only the state confirmed by the server counts.
    for _, entry in pairs(job.expected) do
        if C.get(entry.loc.box) == nil then
            return finish(false, "container disappeared")
        end
    end
    local busy = false
    for _, entry in pairs(job.expected) do
        busy = busy or C.busy(entry.loc.box)
    end
    if not busy and matches_expected() then
        return finish(true)
    elseif G.GetTime() > job.deadline then
        return finish(false, "server state differs")
    end
    wait()
end

function M.active()
    return job ~= nil
end

-- This item is being moved by the mod right now, not by the player.
function M.owns(item)
    return job ~= nil and item ~= nil and job.items[item.GUID] == true
end

-- An item on the cursor after the batch was sent: the player could have seen the move.
function M.on_cursor(item)
    if M.owns(item) and job.task ~= nil then
        job.cursor_flashes = job.cursor_flashes + 1
    end
end

-- Returns true if the move has started, otherwise false and the reason.
function M.run(path, fast, callback)
    if job ~= nil then
        return false, "previous move is not finished"
    end
    local planned, reason = plan(path)
    if planned == nil then
        PS.log("move rejected:", reason)
        return false, reason
    end

    job = planned
    job.fast = fast
    job.callback = callback
    job.index, job.burst, job.waited, job.cursor_flashes = 1, 0, 0, 0
    job.started = G.GetTime()
    job.deadline = job.started + STEP_TIMEOUT

    local ok, err = G.pcall(pump)
    if not ok then
        PS.log("ERROR in mover", err)
        if job ~= nil then
            finish(false, "error")
        end
        return false, "error"
    end
    return true
end
