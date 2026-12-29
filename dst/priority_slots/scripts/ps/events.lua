-- Notices that an item got into the inventory or backpack and starts arranging.
--
-- Compares slots with the previous snapshot every tick. Events are not enough: when equipment
-- is swapped, the game replaces the item in a slot without a "slot is now empty" event.
-- Events only tell the origin: whether the item was on the cursor (moved by the player) or worn.
local G = GLOBAL
local C = PS.containers
local each_slot = C.each_slot

local START_DELAY = 3  -- seconds after joining: items are still loading, this is not a pickup

PS.events = {}
local E = PS.events

local snapshot = nil      -- { boxes = { [box] = { id, slots = { [slot] = guid } } }, where = { [guid] = box }, worn = { [guid] = true } }
local origin = {}         -- guid -> "hand" | "worn": the last thing that happened to the item since the snapshot
local hand_prefabs = {}   -- part of a split stack gets a new guid, so it is recognised by prefab
local queue = {}          -- { guid, only }: items waiting to be arranged
local sorting = false     -- the sort key was pressed and sorting is not finished yet
local refills = {}        -- { box, slot, id, skip }: shared slots waiting to be refilled

local function reset()
    snapshot, origin, hand_prefabs, queue, refills = nil, {}, {}, {}, {}
    sorting = false
end

local function take_snapshot()
    local result = { boxes = {}, where = {}, worn = {} }
    for _, box in ipairs({ "inventory", "backpack" }) do
        local container = C.get(box)
        if container ~= nil then
            result.boxes[box] = { id = container.inst.GUID, slots = {} }
        end
    end
    each_slot(function(box, slot, item)
        if item ~= nil then
            result.boxes[box].slots[slot] = item.GUID
            result.where[item.GUID] = box
        end
    end)
    for _, item in pairs(C.inventory():GetEquips()) do
        result.worn[item.GUID] = true
    end
    return result
end

-- Why the item is in the slot: "new", "worn", "shift", or nil if the player moved it.
local function classify(item, box)
    local last = origin[item.GUID]
    if last ~= nil then
        return last == "worn" and "worn" or nil
    elseif snapshot.worn[item.GUID] then
        return "worn"
    end
    local was_in = snapshot.where[item.GUID]
    if was_in ~= nil then
        return was_in ~= box and "shift" or nil
    end
    return not hand_prefabs[item.prefab] and "new" or nil
end

local function unqueue(guid)
    for i = #queue, 1, -1 do
        if queue[i].guid == guid then
            table.remove(queue, i)
        end
    end
end

-- The content of a shared slot changed: refill it if no item from its list is there.
-- A foreign item placed by hand is left alone.
local function check_shared(box, slot, item, container, before, by_hand)
    for i = #refills, 1, -1 do
        if refills[i].box == box and refills[i].slot == slot then
            table.remove(refills, i)
        end
    end
    local kind = C.kind(container)
    local prefabs = PS.store.list(kind, slot)
    if prefabs == nil or #prefabs < 2 or by_hand or item ~= nil and PS.store.has(kind, slot, item.prefab) then
        return
    end
    refills[#refills + 1] = { box = box, slot = slot, id = before.id, skip = before.slots[slot] }
end

local function collect_changes()
    local fresh = take_snapshot()
    each_slot(function(box, slot, item, container)
        local before = snapshot.boxes[box]
        -- A backpack that was just put on: its content does not count as picked up.
        if before == nil or before.id ~= fresh.boxes[box].id or before.slots[slot] == (item ~= nil and item.GUID or nil) then
            return
        end
        local reason = item ~= nil and classify(item, box) or nil
        check_shared(box, slot, item, container, before, item ~= nil and reason == nil)
        if item == nil then
            return
        end
        unqueue(item.GUID)
        if reason ~= nil then
            PS.log("arrived", PS.describe(item), "in", box .. ":" .. slot, "reason=" .. reason)
            queue[#queue + 1] = { guid = item.GUID, only = reason == "shift" and box or nil }
        end
    end)
    snapshot, origin, hand_prefabs = fresh, {}, {}
end

local function router_state()
    local state, found = { boxes = {} }, {}
    local backpack = C.get("backpack")
    each_slot(function(box, slot, item, container)
        local content = state.boxes[box]
        if content == nil then
            content = { size = container:GetNumSlots(), items = {}, rights = {}, order = {}, kind = C.kind(container) }
            state.boxes[box] = content
        end
        local prefabs = PS.store.list(content.kind, slot)
        if prefabs ~= nil then
            content.rights[slot], content.order[slot] = {}, prefabs
            for _, prefab in ipairs(prefabs) do
                content.rights[slot][prefab] = true
            end
        end
        if item ~= nil then
            content.items[slot] = {
                guid = item.GUID,
                prefab = item.prefab,
                locked = item.replica.inventoryitem:IsLockedInSlot()
                    or not item.replica.inventoryitem:CanGoInContainer(),
                no_backpack = backpack ~= nil and not backpack:CanTakeItemInSlot(item),
            }
            found[item.GUID] = { box = box, slot = slot }
        end
    end)
    return state, found
end

local function on_moved(result)
    if not result.ok or snapshot == nil then
        reset()
        return
    end
    -- Record our own moves in the snapshot, so they are not taken for the player's.
    for _, entry in pairs(result.expected) do
        local content = snapshot.boxes[entry.loc.box]
        if content ~= nil then
            content.slots[entry.loc.slot] = entry.guid
        end
        if entry.guid ~= nil then
            snapshot.where[entry.guid] = entry.loc.box
        end
    end
end

local function start_move(path, why)
    local names = {}
    for i, loc in ipairs(path) do
        names[i] = C.name(loc)
    end
    PS.log(why, table.concat(names, " -> "))
    return PS.mover.run(path, true, on_moved)
end

local function process_queue()
    -- Shared slots first: the right item and the foreign one then trade places in a single move.
    while #refills > 0 do
        local entry = table.remove(refills, 1)
        local container = C.get(entry.box)
        local prefabs = container ~= nil and container.inst.GUID == entry.id
            and PS.store.list(C.kind(container), entry.slot) or nil
        local path = prefabs ~= nil and PS.router.refill(router_state(), entry, prefabs, entry.skip) or nil
        if path ~= nil then
            start_move(path, "refill")
            return
        end
    end
    while #queue > 0 do
        local entry = table.remove(queue, 1)
        local state, found = router_state()
        local from = found[entry.guid]
        local path = from ~= nil and PS.router.route(state, from, entry.only) or nil
        if path ~= nil then
            start_move(path, "route")
            return
        end
    end
    if sorting then
        local path = PS.router.sort_step((router_state()))
        -- Never retry a rejected move, or sorting would be stuck on it forever.
        if path == nil or not start_move(path, "sort") then
            PS.log("sort finished")
            sorting = false
        end
    end
end

-- All items have reached the client, the server has answered, the cursor is free.
local function settled()
    if PS.mover.active() or C.cursor() ~= nil or C.busy("inventory") then
        return false
    end
    if C.get("backpack") ~= nil and C.busy("backpack") then
        return false
    end
    local ready = true
    each_slot(function(_, _, item)
        ready = ready and (item == nil or item.replica.inventoryitem ~= nil)
    end)
    return ready
end

local function changed()
    local result = false
    for _, box in ipairs({ "inventory", "backpack" }) do
        local container, before = C.get(box), snapshot.boxes[box]
        if (container ~= nil and container.inst.GUID or nil) ~= (before ~= nil and before.id or nil) then
            return true
        end
    end
    each_slot(function(box, slot, item)
        result = result or (item ~= nil and item.GUID or nil) ~= snapshot.boxes[box].slots[slot]
    end)
    return result
end

local function tick()
    local inventory = C.inventory()
    if inventory == nil or not inventory:IsVisible() then
        -- Death or transformation: items change on their own, so start from a clean snapshot.
        reset()
        PS.hands.reset()
        return
    end
    if not settled() then
        return
    end
    if snapshot == nil then
        reset()
        snapshot = take_snapshot()
    elseif changed() then
        collect_changes()
    else
        -- Worn items can change without any slot changing (e.g. equipped straight from the ground).
        if G.next(origin) ~= nil then
            snapshot, origin, hand_prefabs = take_snapshot(), {}, {}
        end
    end
    PS.hands.update()
    process_queue()
    if not PS.mover.active() then
        PS.hands.run(G.ThePlayer)
    end
end

function E.on_cursor(item)
    if item ~= nil and not PS.mover.owns(item) then
        sorting = false  -- the player is handling items, stay out of the way
        origin[item.GUID] = "hand"
        hand_prefabs[item.prefab] = true
    end
end

function E.on_equip(item)
    if item ~= nil then
        origin[item.GUID] = "worn"
    end
end

-- Puts everything in the inventory and backpack into its own slots.
function E.sort()
    PS.log("sort requested")
    sorting = true
end

function E.attach(player)
    reset()
    PS.hands.reset()
    player:DoTaskInTime(START_DELAY, PS.safe("events start", function(inst)
        if inst == G.ThePlayer then
            inst:DoPeriodicTask(0, PS.safe("events tick", tick))
        end
    end))
end
