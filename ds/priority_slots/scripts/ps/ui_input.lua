-- Binding mode: while the bind key is held, left click binds an item to the slot, right click removes the last binding.
-- A tap of the bind key equips the previous item, the sort key puts items into their own slots.
-- Keys can be changed in the mod settings.
local G = GLOBAL
local BIND_KEY = PS.settings.bind_key
local SORT_KEY = PS.settings.sort_key   -- nil: disabled
local SWAP_KEY = PS.settings.swap_key   -- nil: no separate key
local OVERLAY_DELAY = PS.settings.overlay_delay  -- seconds of holding before the icons appear
local TAP = 0.25                -- seconds: released earlier and no slot was clicked, so it is a tap

PS.input = {}
local I = PS.input
local binding = false
local watcher = nil
local pressed_at = 0
local clicked = false
local shown = false

-- The mod's keys must not work in the console, menus and the map: they are separate screens.
function I.in_game()
    local player = G.GetPlayer()
    return player ~= nil and player.HUD ~= nil and G.TheFrontEnd:GetActiveScreen() == player.HUD
end

local function stop()
    if watcher ~= nil then
        watcher:Cancel()
        watcher = nil
    end
    if binding then
        binding, shown = false, false
        PS.overlay.show(false)
    end
end

-- A short delay keeps a tap from flashing the icons. Binding works even before they appear.
local function show_overlay()
    if not shown then
        shown = true
        PS.overlay.show(true)
    end
end

local function swap()
    if I.in_game() then
        PS.hands.request()
    end
end

local function release()
    local tap = binding and not clicked and G.GetTime() - pressed_at < TAP
    stop()
    if tap and PS.settings.swap_on_tap then
        swap()
    end
end

local function start()
    if binding or not I.in_game() then
        return
    end
    binding, clicked, pressed_at = true, false, G.GetTime()
    if OVERLAY_DELAY <= 0 then
        show_overlay()
    end
    -- The key release can be missed (Alt+Tab, a menu opened), so keep checking.
    watcher = G.GetPlayer():DoPeriodicTask(0, PS.safe("bind key watcher", function()
        if not G.TheInput:IsKeyDown(BIND_KEY) or not I.in_game() then
            stop()
        elseif G.GetTime() - pressed_at >= OVERLAY_DELAY then
            show_overlay()
        end
    end))
end

local function play(sound)
    G.TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/" .. sound)
end

local function bind(slot, kind)
    local item = slot.container:GetItemInSlot(slot.num)
    if item == nil then
        return false
    end
    local inventoryitem = item.components.inventoryitem
    return PS.store.bind(kind, slot.num, item.prefab, inventoryitem:GetImage(), inventoryitem:GetAtlas())
end

-- true if binding mode handled the click and the game must not get it.
local function on_click(slot, control)
    local kind = binding and PS.containers.kind(slot.container) or nil
    if kind == nil then
        return false
    end
    clicked = true
    show_overlay()
    local changed
    if control == G.CONTROL_ACCEPT then
        changed = bind(slot, kind)
    elseif control == G.CONTROL_SECONDARY then
        changed = PS.store.unbind_last(kind, slot.num)
    else
        return false
    end
    play(changed and "click_object" or "click_negative")
    PS.overlay.refresh()
    return true
end

function I.register(slot)
    local on_control = slot.OnControl
    slot.OnControl = function(self, control, down)
        if down and binding then
            local ok, handled = G.pcall(on_click, self, control)
            if not ok then
                PS.log("ERROR in slot click", handled)
            end
            if not ok or handled then
                return true
            end
        end
        return on_control(self, control, down)
    end
end

-- The game restarts Lua when leaving the world, so the handlers are never removed.
function I.attach()
    local input = G.TheInput
    input:AddKeyDownHandler(BIND_KEY, PS.safe("bind key down", start))
    input:AddKeyUpHandler(BIND_KEY, PS.safe("bind key up", release))
    if SORT_KEY ~= nil then
        input:AddKeyDownHandler(SORT_KEY, PS.safe("sort key", function()
            if I.in_game() then
                PS.events.sort()
            end
        end))
    end
    if SWAP_KEY ~= nil then
        input:AddKeyDownHandler(SWAP_KEY, PS.safe("swap key", swap))
    end
end
