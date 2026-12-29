-- The only access point to the player's inventory and backpack.
-- A location is a table { box = "inventory" | "backpack", slot = N }.
local G = GLOBAL

PS.containers = {}
local C = PS.containers

function C.inventory()
    local player = G.GetPlayer()
    return player ~= nil and player.components.inventory or nil
end

-- Inventory or container component, or nil if it is missing or closed.
function C.get(box)
    local inventory = C.inventory()
    if inventory == nil or box == "inventory" then
        return inventory
    end
    local overflow = inventory.overflow
    local backpack = overflow ~= nil and overflow.components.container or nil
    if backpack ~= nil and backpack:IsOpenedBy(G.GetPlayer()) then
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

-- false while the player is dead or the inventory bar is hidden (Woodie as a beaver).
function C.usable()
    local player = G.GetPlayer()
    if C.inventory() == nil or player.HUD == nil or player.HUD.controls == nil then
        return false
    end
    local bar, health = player.HUD.controls.inv, player.components.health
    return bar ~= nil and bar.shown ~= false and not (health ~= nil and health:IsDead())
end

-- Items the game itself does not let the player move (Hamlet: shop shelves, Wilba's fur).
function C.locked(item)
    local equippable = item.components.equippable
    return item.onshelf ~= nil
        or not item.components.inventoryitem.cangoincontainer
        or equippable ~= nil and equippable.un_unequipable == true
end

-- Which set of bindings the container of an on-screen slot belongs to:
-- "inventory", the backpack prefab, or nil (a chest, a boat or anything else).
function C.kind(container)
    if container == nil then
        return nil
    elseif container == C.inventory() then
        return "inventory"
    elseif container == C.get("backpack") then
        return container.inst.prefab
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
