-- Priority Slots: binds items to slots and keeps them there.
local G = GLOBAL

PS = {}

-- Settings store the key name; "NONE" and "TAP" are not keys, so they give nil.
local function key(name)
    return G.rawget(G, "KEY_" .. tostring(GetModConfigData(name)))
end
PS.settings = {
    bind_key = key("bind_key") or G.KEY_R,
    swap_key = key("swap_key"),
    swap_on_tap = GetModConfigData("swap_key") == "TAP",
    sort_key = key("sort_key"),
    overlay_delay = GetModConfigData("overlay_delay") or 0.12,
}

modimport("scripts/ps/log.lua")
modimport("scripts/ps/containers.lua")
modimport("scripts/ps/mover.lua")
modimport("scripts/ps/store.lua")
modimport("scripts/ps/router.lua")
modimport("scripts/ps/hands.lua")
modimport("scripts/ps/events.lua")
modimport("scripts/ps/ui_overlay.lua")
modimport("scripts/ps/ui_input.lua")
modimport("scripts/ps/ui_config.lua")

AddClassPostConstruct("screens/modconfigurationscreen", PS.safe("config screen", function(screen, name)
    if name == modname then
        PS.config.attach(screen)
    end
end))

AddClassPostConstruct("widgets/invslot", PS.safe("invslot", function(slot)
    PS.overlay.register(slot)
    PS.input.register(slot)
end))

AddSimPostInit(PS.safe("simpostinit", function(player)
    PS.store.load()
    player:ListenForEvent("newactiveitem", PS.safe("newactiveitem", function(_, data)
        PS.events.on_cursor(data ~= nil and data.item or nil)
    end))
    player:ListenForEvent("equip", PS.safe("equip", function(_, data)
        PS.events.on_equip(data ~= nil and data.item or nil)
    end))
    PS.events.attach(player)
    PS.input.attach()
    PS.log("loaded, save=" .. tostring(PS.store.world_id()), "bindings=" .. PS.store.count())
end))
