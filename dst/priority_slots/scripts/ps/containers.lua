-- The only access point to the player's inventory and backpack. Replicas only.
-- A location is a table { box = "inventory" | "backpack", slot = N }.
local G = GLOBAL

PS.containers = {}
local C = PS.containers

function C.inventory()
    local player = G.ThePlayer
    return player ~= nil and player.replica.inventory or nil
end

-- Container replica, or nil if it is missing or closed (the server would refuse actions).
function C.get(box)
    local inventory = C.inventory()
    if inventory == nil or box == "inventory" then
        return inventory
    end
    local backpack = inventory:GetOverflowContainer()
    if backpack ~= nil and backpack:IsOpenedBy(G.ThePlayer) then
        return backpack
    end
end

function C.item(loc)
    local container = C.get(loc.box)
    return container ~= nil and container:GetItemInSlot(loc.slot) or nil
end

function C.cursor()
    local inventory = C.inventory()
    return inventory ~= nil and inventory:GetActiveItem() or nil
end

function C.name(loc)
    return loc.box .. ":" .. loc.slot
end

-- The host's classified has no IsBusy: actions run at once there, nothing to wait for.
local function classified_busy(container)
    local classified = container.classified
    return classified ~= nil and classified.IsBusy ~= nil and classified:IsBusy()
end

function C.busy(box)
    local inventory, container = C.inventory(), C.get(box)
    if inventory == nil or container == nil then
        return true
    end
    return classified_busy(inventory) or classified_busy(container)
end

-- Clears the client's "waiting for server" state, so the next action can be sent in the same frame.
-- These fields are private: if they are missing, returns false and the mover takes the slow path.
local function release(container)
    if not classified_busy(container) then
        return true
    end
    local classified = container.classified
    local task = classified._refreshtask
    if task == nil or type(task.Cancel) ~= "function" then
        return false
    end
    task:Cancel()
    classified._refreshtask = nil
    classified._busy = false
    return not classified_busy(container)
end

function C.release(box)
    local inventory, container = C.inventory(), C.get(box)
    return inventory ~= nil and container ~= nil and release(inventory) and release(container)
end

-- Which set of bindings the container of an on-screen slot belongs to:
-- "inventory", the backpack prefab, or nil (a chest or anything else).
-- Compare GUIDs: the game replaces entities with proxies during prediction.
function C.kind(container)
    local inventory = C.inventory()
    if inventory == nil or container == nil or container.inst == nil then
        return nil
    elseif container.inst.GUID == G.ThePlayer.GUID then
        return "inventory"
    end
    local backpack = inventory:GetOverflowContainer()
    if backpack ~= nil and backpack.inst.GUID == container.inst.GUID then
        return backpack.inst.prefab
    end
end

-- Calls fn(box, slot, item, container) for every inventory and backpack slot.
function C.each_slot(fn)
    for _, box in ipairs({ "inventory", "backpack" }) do
        local container = C.get(box)
        if container ~= nil then
            for slot = 1, container:GetNumSlots() do
                fn(box, slot, container:GetItemInSlot(slot), container)
            end
        end
    end
end
