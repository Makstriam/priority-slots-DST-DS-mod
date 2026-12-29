-- Priority Slots: binds items to slots and keeps them there.
local G = GLOBAL

PS = {}

-- Settings store the key name; "NONE" and "TAP" are not keys, so they give nil.
local function key(name)
    return G.rawget(G, "KEY_" .. tostring(GetModConfigData(name, true)))
end
PS.settings = {
    bind_key = key("bind_key") or G.KEY_R,
    swap_key = key("swap_key"),
    swap_on_tap = GetModConfigData("swap_key", true) == "TAP",
    sort_key = key("sort_key"),
    overlay_delay = GetModConfigData("overlay_delay", true) or 0.12,
}

modimport("scripts/ps/log")
modimport("scripts/ps/containers")
modimport("scripts/ps/mover")
modimport("scripts/ps/store")
modimport("scripts/ps/router")
modimport("scripts/ps/hands")
modimport("scripts/ps/events")
modimport("scripts/ps/ui_overlay")
modimport("scripts/ps/ui_input")
modimport("scripts/ps/ui_config")

AddClassPostConstruct("screens/redux/modconfigurationscreen", PS.safe("config screen", function(screen, name)
    if name == modname then
        PS.config.attach(screen)
    end
end))

AddClassPostConstruct("widgets/invslot", PS.safe("invslot", function(slot)
    PS.overlay.register(slot)
    PS.input.register(slot)
end))

AddPlayerPostInit(PS.safe("playerpostinit", function(player)
    player:ListenForEvent("newactiveitem", PS.safe("newactiveitem", function(inst, data)
        if inst == G.ThePlayer then
            local item = data ~= nil and data.item or nil
            PS.mover.on_cursor(item)
            PS.events.on_cursor(item)
        end
    end))
    player:ListenForEvent("equip", PS.safe("equip", function(inst, data)
        if inst == G.ThePlayer then
            PS.events.on_equip(data ~= nil and data.item or nil)
        end
    end))
    PS.events.attach(player)
    player:DoTaskInTime(3, PS.safe("world report", function(inst)
        if inst == G.ThePlayer then
            PS.log("world=" .. tostring(PS.store.world_id()),
                "session=" .. tostring(G.TheNet:GetSessionIdentifier()),
                "cave=" .. tostring(G.TheWorld:HasTag("cave")), "bindings=" .. PS.store.count())
        end
    end))
end))

AddSimPostInit(PS.safe("simpostinit", function()
    PS.log("loaded, ismastersim=", G.TheWorld.ismastersim)
    PS.store.load()

    local handlers = PS.input.attach()
    G.TheWorld:ListenForEvent("onremove", function()
        for _, handler in ipairs(handlers) do
            handler:Remove()
        end
    end)
end))
