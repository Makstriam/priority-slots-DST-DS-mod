-- Decides where an arrived item goes. Pure functions: nothing is moved, the game is not read.
--
-- state.boxes[box] = { size = N, items = { [slot] = item }, rights = { [slot] = { prefab = true } },
--                      order = { [slot] = { prefab, ... } } }  -- the same list in binding order
-- item = { guid, prefab, locked, no_backpack }
-- Returns a path for the mover { location, location, ... }, or nil if there is nothing to move.

PS.router = {}
local R = PS.router

local ORDER = { "inventory", "backpack" }

local function at(box, slot)
    return { box = box, slot = slot }
end

local function has_rights(state, item, loc)
    local rights = state.boxes[loc.box].rights[loc.slot]
    return rights ~= nil and rights[item.prefab] == true
end

local function can_enter(item, box)
    return not (box == "backpack" and item.no_backpack)
end

-- Own slot: in each container an empty one first, then one taken by a foreign item.
local function own_slot(state, item, only)
    for _, box in ipairs(ORDER) do
        local content = state.boxes[box]
        if content ~= nil and (only == nil or only == box) and can_enter(item, box) then
            local taken = nil
            for slot = 1, content.size do
                local loc = at(box, slot)
                if has_rights(state, item, loc) then
                    local occupant = content.items[slot]
                    if occupant == nil then
                        return loc
                    elseif taken == nil and not occupant.locked and not has_rights(state, occupant, loc) then
                        taken = loc
                    end
                end
            end
            if taken ~= nil then
                return taken
            end
        end
    end
end

-- Free slot: empty and not bound to anything. The container "first" is searched first.
local function free_slot(state, item, first, only, except)
    for _, box in ipairs({ first, first == "inventory" and "backpack" or "inventory" }) do
        local content = state.boxes[box]
        if content ~= nil and (only == nil or only == box) and can_enter(item, box) then
            for slot = 1, content.size do
                if content.items[slot] == nil and content.rights[slot] == nil
                    and not (box == except.box and slot == except.slot) then
                    return at(box, slot)
                end
            end
        end
    end
end

-- A copy of the layout: the chain changes it on the way. The item from "from" is already in hand.
local function copy_without(state, from)
    local copy = { boxes = {} }
    for box, content in pairs(state.boxes) do
        local items = {}
        for slot, item in pairs(content.items) do
            items[slot] = item
        end
        copy.boxes[box] = { size = content.size, items = items, rights = content.rights }
    end
    copy.boxes[from.box].items[from.slot] = nil
    return copy
end

-- Puts held into target and leads displaced items further along the chain.
local function chain(copy, from, held, target, only)
    local path = { from }
    -- Every step puts an item into its own slot, where it cannot be displaced again, so the loop ends.
    while true do
        path[#path + 1] = target
        local items = copy.boxes[target.box].items
        local displaced = items[target.slot]
        items[target.slot] = held
        if displaced == nil then
            return path
        end
        held = displaced
        target = own_slot(copy, held, only) or free_slot(copy, held, target.box, only, from) or from
        if target == from and not can_enter(held, from.box) then
            return nil
        end
    end
end

-- from: where the arrived item is; only: do not leave this container.
function R.route(state, from, only)
    local held = state.boxes[from.box].items[from.slot]
    if held == nil or held.locked or has_rights(state, held, from) then
        return nil
    end

    local copy = copy_without(state, from)
    local target = own_slot(copy, held, only)
    if target == nil then
        -- No own slot: only vacate a slot that is bound to other items.
        if state.boxes[from.box].rights[from.slot] == nil then
            return nil
        end
        target = free_slot(copy, held, from.box, only, from)
        if target == nil then
            return nil
        end
    end

    return chain(copy, from, held, target, only)
end

-- Fills a vacated shared slot. prefabs: its list in binding order;
-- skip: guid of the item that was just taken out, it is not put back.
function R.refill(state, target, prefabs, skip)
    local occupant = state.boxes[target.box].items[target.slot]
    if occupant ~= nil and (occupant.locked or has_rights(state, occupant, target)) then
        return nil
    end
    for _, prefab in ipairs(prefabs) do
        for _, box in ipairs(ORDER) do
            local content = state.boxes[box]
            for slot = 1, content ~= nil and content.size or 0 do
                local item, from = content.items[slot], at(box, slot)
                if item ~= nil and item.prefab == prefab and item.guid ~= skip and not item.locked
                    and can_enter(item, target.box) and not has_rights(state, item, from) then
                    local path = chain(copy_without(state, from), from, item, target)
                    if path ~= nil then
                        return path
                    end
                end
            end
        end
    end
end

-- The next sorting move, or nil if everything is in place.
-- Each move fills an own slot or vacates a foreign one and is never undone, so sorting ends.
function R.sort_step(state)
    for _, box in ipairs(ORDER) do
        local content = state.boxes[box]
        for slot = 1, content ~= nil and content.size or 0 do
            local prefabs = content.order[slot]
            local path = prefabs ~= nil and R.refill(state, at(box, slot), prefabs) or nil
            if path ~= nil then
                return path
            end
        end
    end
    -- Foreign items are still in bound slots: move them to free ones.
    for _, box in ipairs(ORDER) do
        local content = state.boxes[box]
        for slot = 1, content ~= nil and content.size or 0 do
            local path = content.rights[slot] ~= nil and R.route(state, at(box, slot)) or nil
            if path ~= nil then
                return path
            end
        end
    end
end
