-- Bindings "slot -> list of items", separate for each world, in one client-side file.
-- data.worlds[id].sets[name][kind]["3"] = { "axe", "pickaxe" }
-- kind: "inventory" or a backpack prefab. Slot numbers are strings, so JSON does not make an array.
local G = GLOBAL

local FILE = "priority_slots_data"
local VERSION = 1

PS.store = {}
local S = PS.store
local data = nil

local function parse(text)
    local ok, decoded = G.pcall(G.json.decode, text)
    if ok and type(decoded) == "table" and decoded.version == VERSION and type(decoded.worlds) == "table" then
        decoded.icons = type(decoded.icons) == "table" and decoded.icons or {}
        return decoded
    end
end

function S.load()
    G.TheSim:GetPersistentString(FILE, function(ok, text)
        local loaded = nil
        if ok and text ~= nil and text ~= "" then
            loaded = parse(text)
            if loaded == nil then
                PS.log("saved bindings are unreadable, keeping a copy in", FILE .. "_broken")
                G.TheSim:SetPersistentString(FILE .. "_broken", text, false)
            end
        end
        data = loaded or { version = VERSION, worlds = {}, icons = {} }
    end)
end

local function save()
    G.TheSim:SetPersistentString(FILE, G.json.encode(data), false)
end

-- The surface and the caves report the same master world id to the client.
-- It arrives over the network shortly after loading, so it is read on every access.
function S.world_id()
    local net = G.TheWorld ~= nil and G.TheWorld.net or nil
    local shardstate = net ~= nil and net.components.shardstate or nil
    local id = shardstate ~= nil and shardstate:GetMasterSessionId() or nil
    if id == nil or id == "" then
        id = G.TheNet:GetSessionIdentifier()
    end
    return id ~= "" and id or nil
end

-- Bindings of the current world; without create returns nil for a new world.
local function current_set(create)
    local id = data ~= nil and S.world_id() or nil
    if id == nil then
        return nil
    end
    if data.worlds[id] == nil and create then
        data.worlds[id] = { active = "default", sets = { default = {} } }
    end
    local world = data.worlds[id]
    return world ~= nil and world.sets[world.active] or nil
end

function S.list(kind, slot)
    local set = current_set(false)
    return set ~= nil and set[kind] ~= nil and set[kind][tostring(slot)] or nil
end

-- Whether the slot is bound to the item.
function S.has(kind, slot, prefab)
    for _, bound in ipairs(S.list(kind, slot) or {}) do
        if bound == prefab then
            return true
        end
    end
    return false
end

-- Adds a binding. An item may have several own slots.
function S.bind(kind, slot, prefab, image)
    if S.has(kind, slot, prefab) then
        return false
    end
    local set = current_set(true)
    if set == nil then
        return false
    end
    local key = tostring(slot)
    set[kind] = set[kind] or {}
    set[kind][key] = set[kind][key] or {}
    table.insert(set[kind][key], prefab)
    data.icons[prefab] = image
    save()
    PS.log("bind", prefab, "->", kind, slot, "world=" .. tostring(S.world_id()))
    return true
end

function S.unbind_last(kind, slot)
    local prefabs = S.list(kind, slot)
    if prefabs == nil then
        return false
    end
    local prefab = table.remove(prefabs)
    if #prefabs == 0 then
        current_set(false)[kind][tostring(slot)] = nil
    end
    save()
    PS.log("unbind", prefab, "from", kind, slot)
    return true
end

function S.icon(prefab)
    return data ~= nil and data.icons[prefab] or nil
end

function S.count()
    local total = 0
    for _, slots in pairs(current_set(false) or {}) do
        for _, prefabs in pairs(slots) do
            total = total + #prefabs
        end
    end
    return total
end
