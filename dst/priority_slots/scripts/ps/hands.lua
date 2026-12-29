-- Remembers what was held and equips the previous item on request.
-- Equips it the same way as a right click on the slot; the usual rules place the old item.
local G = GLOBAL
local C = PS.containers

local WAIT = 1        -- seconds to wait for the cursor, the server and the character to be free
local MAX_HISTORY = 5

PS.hands = {}
local H = PS.hands
local current = nil        -- { guid, prefab } of the held item
local history = {}         -- what was held before, most recent last
local wanted_until = nil

function H.reset()
    current, history, wanted_until = nil, {}, nil
end

local function forget(guid)
    for i = #history, 1, -1 do
        if history[i].guid == guid then
            table.remove(history, i)
        end
    end
end

-- Called once the server has answered, so intermediate states never get into the history.
function H.update()
    local item = C.inventory():GetEquippedItem(G.EQUIPSLOTS.HANDS)
    local guid = item ~= nil and item.GUID or nil
    if guid == (current ~= nil and current.guid or nil) then
        return
    end
    if current ~= nil then
        forget(current.guid)
        history[#history + 1] = current
        if #history > MAX_HISTORY then
            table.remove(history, 1)
        end
    end
    current = item ~= nil and { guid = guid, prefab = item.prefab } or nil
    forget(guid)
end

-- The most recent item from the history that is still carried. A broken one is replaced by the same kind.
local function find_previous()
    for i = #history, 1, -1 do
        local entry, same = history[i], nil
        local exact = nil
        C.each_slot(function(_, _, item)
            if item ~= nil and item.GUID == entry.guid then
                exact = item
            elseif item ~= nil and same == nil and item.prefab == entry.prefab then
                same = item
            end
        end)
        if exact ~= nil then
            return exact
        elseif same ~= nil and not (current ~= nil and current.prefab == entry.prefab) then
            return same
        end
    end
end

-- With Ctrl or Shift a right click on the slot can mean "drop", so make sure it means "equip".
local function can_equip(player, item)
    local picker = player.components.playeractionpicker
    local action = picker ~= nil and picker:GetInventoryActions(item)[1] or nil
    return action ~= nil and action.action == G.ACTIONS.EQUIP
end

local function is_busy(player)
    return player:HasTag("busy") or player.sg ~= nil and player.sg:HasStateTag("busy")
end

function H.request()
    wanted_until = G.GetTime() + WAIT
end

-- Called every tick while the cursor is free and the mod is not moving anything.
function H.run(player)
    if wanted_until == nil then
        return
    elseif G.GetTime() > wanted_until then
        wanted_until = nil
        return
    elseif is_busy(player) then
        return
    end
    wanted_until = nil

    local item = find_previous()
    if item == nil or not can_equip(player, item) then
        PS.log("previous item:", item ~= nil and PS.describe(item) .. " cannot be equipped now" or "none")
        G.TheFocalPoint.SoundEmitter:PlaySound("dontstarve/HUD/click_negative")
        return
    end
    PS.log("previous item:", PS.describe(item))
    C.inventory():UseItemFromInvTile(item)
end
