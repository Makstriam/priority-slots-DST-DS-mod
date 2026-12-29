-- Moves items along a chain of locations.
-- path = { A, B, C }: the item from A goes to B, from B to C. The last location is empty or A again.
-- Everything happens at once. Items never touch the cursor.
local C = PS.containers

PS.mover = {}
local M = PS.mover

-- Checks the whole chain before touching anything, so it never stops halfway.
local function check(path)
    if #path < 2 then
        return "path is too short"
    elseif C.cursor() ~= nil then
        return "cursor is not empty"
    end

    local first, seen, held = C.name(path[1]), {}, nil
    for i, loc in ipairs(path) do
        local name, container = C.name(loc), C.get(loc.box)
        if container == nil or loc.slot < 1 or loc.slot > container:GetNumSlots() then
            return name .. " is not available"
        elseif seen[name] and not (i == #path and name == first) then
            return name .. " is used twice"
        end
        seen[name] = true

        local item = nil
        if i == 1 or name ~= first then
            item = C.item(loc)
        end
        if item ~= nil and C.locked(item) then
            return PS.describe(item) .. " is locked"
        elseif i < #path and item == nil then
            return name .. " is empty"
        elseif i == #path and item ~= nil then
            return name .. " is occupied at the end of the path"
        end

        if held ~= nil then
            local stackable = held.components.stackable
            if not container:CanTakeItemInSlot(held, loc.slot) then
                return PS.describe(held) .. " cannot go to " .. name
            elseif stackable ~= nil and stackable:StackSize() > 1 and not container.acceptsstacks then
                return name .. " does not accept stacks"
            end
        end
        held = item
    end
end

local function put(item, loc)
    local container = C.get(loc.box)
    if loc.box == "inventory" then
        container:GiveItem(item, loc.slot, nil, true)
    else
        container:GiveItem(item, loc.slot, nil, true, true)
    end
    if container:GetItemInSlot(loc.slot) == item then
        return true
    end
    -- Should not happen. Never leave an item without an owner.
    PS.log("ERROR", PS.describe(item), "did not get into", C.name(loc))
    if item:IsValid() and item.components.inventoryitem.owner == nil then
        C.inventory():GiveItem(item)
    end
    return false
end

-- Returns true if the items were moved.
function M.run(path)
    local problem = check(path)
    if problem ~= nil then
        PS.log("move rejected:", problem)
        return false
    end
    local ok = true
    local held = C.get(path[1].box):RemoveItemBySlot(path[1].slot)
    for i = 2, #path do
        local loc = path[i]
        local target = C.get(loc.box):RemoveItemBySlot(loc.slot)
        ok = put(held, loc) and ok
        held = target
    end
    return ok
end
