-- Overlay with bindings on top of the slots. Visible only in binding mode.
local G = GLOBAL
local require = G.require
local Widget = require("widgets/widget")
local Image = require("widgets/image")
local Text = require("widgets/text")

local ATLAS, TEX = "images/global.xml", "square.tex"
local SIZE, THICK, HALF = 64, 3, 34
local PAPER = { 0.72, 0.62, 0.44, 0.92 }
local YELLOW = { 1, 0.8, 0, 1 }
local ORANGE = { 1, 0.45, 0, 1 }
local BROWN = { 0.23, 0.12, 0.05, 1 }

-- The frame of a shared slot is stitched: it differs by shape, not only by color.
local STITCH_LENGTH = 9
local STITCH_POSITIONS = { -30, -15, 0, 15, 30 }

PS.overlay = {}
local O = PS.overlay
local slots = G.setmetatable({}, { __mode = "k" })
local visible = false

-- Check the atlas: SetTexture with a missing atlas crashes the game.
local function has_image(atlas, image)
    return atlas ~= nil and G.softresolvefilepath(atlas) ~= nil and G.TheSim:AtlasContains(atlas, image)
end

-- The saved atlas first: items from other mods often have their own.
local function icon_texture(prefab)
    local saved = PS.store.icon(prefab)
    if saved ~= nil and has_image(saved.atlas, saved.image) then
        return saved.atlas, saved.image
    end
    local image = prefab .. ".tex"
    local atlas = G.GetInventoryItemAtlas(image)
    if has_image(atlas, image) then
        return atlas, image
    end
end

local function set_icon(icon, prefab, size, x)
    local atlas, image
    if prefab ~= nil then
        atlas, image = icon_texture(prefab)
    end
    if atlas == nil then
        icon:Hide()
        return
    end
    icon:SetTexture(atlas, image)
    icon:SetSize(size, size)
    icon:SetPosition(x, 0)
    icon:Show()
end

local function create_stitches(root)
    local stitches = root:AddChild(Widget("ps_stitches"))
    local function add(width, height, x, y)
        local stitch = stitches:AddChild(Image(ATLAS, TEX))
        stitch:SetTint(G.unpack(ORANGE))
        stitch:SetSize(width, height)
        stitch:SetPosition(x, y)
    end
    for _, offset in ipairs(STITCH_POSITIONS) do
        for _, side in ipairs({ HALF, -HALF }) do
            add(STITCH_LENGTH, THICK, offset, side)
            add(THICK, STITCH_LENGTH, side, offset)
        end
    end
    return stitches
end

local function create(slot)
    local root = slot:AddChild(Widget("ps_overlay"))
    root:SetClickable(false)

    local paper = root:AddChild(Image(ATLAS, TEX))
    paper:SetTint(G.unpack(PAPER))
    paper:SetSize(SIZE, SIZE)

    local border = {}
    for _, side in ipairs({
        { SIZE + THICK * 2, THICK, 0, HALF },
        { SIZE + THICK * 2, THICK, 0, -HALF },
        { THICK, SIZE + THICK * 2, -HALF, 0 },
        { THICK, SIZE + THICK * 2, HALF, 0 },
    }) do
        local line = root:AddChild(Image(ATLAS, TEX))
        line:SetSize(side[1], side[2])
        line:SetPosition(side[3], side[4])
        border[#border + 1] = line
    end

    local first, second = root:AddChild(Image(ATLAS, TEX)), root:AddChild(Image(ATLAS, TEX))
    local more = root:AddChild(Text(G.NUMBERFONT, 26))
    more:SetPosition(0, -22)
    return { root = root, border = border, stitches = create_stitches(root), first = first, second = second, more = more }
end

local function refresh(slot)
    local kind = visible and PS.containers.kind(slot.container) or nil
    local prefabs = kind ~= nil and PS.store.list(kind, slot.num) or nil
    if prefabs == nil then
        if slot.ps_overlay ~= nil then
            slot.ps_overlay.root:Hide()
        end
        return
    end

    slot.ps_overlay = slot.ps_overlay or create(slot)
    local overlay, shared = slot.ps_overlay, #prefabs > 1
    set_icon(overlay.first, prefabs[1], shared and 32 or 56, shared and -16 or 0)
    set_icon(overlay.second, prefabs[2], 32, 16)
    overlay.more:SetString(#prefabs > 2 and ("+" .. (#prefabs - 2)) or "")
    for _, line in ipairs(overlay.border) do
        line:SetTint(G.unpack(shared and BROWN or YELLOW))
    end
    if shared then
        overlay.stitches:Show()
    else
        overlay.stitches:Hide()
    end
    overlay.root:Show()
    overlay.root:MoveToFront()
end

local function ignore() end

function O.register(slot)
    slots[slot] = true
    -- A new item icon is added on top of everything: bring the overlay back up.
    local set_tile = slot.SetTile
    slot.SetTile = function(self, ...)
        local old = self.tile
        set_tile(self, ...)
        -- The pickup animation shows the tile when it ends, but the mod may have moved the item by then.
        if old ~= nil and old ~= self.tile then
            old.Show, old.ScaleTo = ignore, ignore
        end
        if visible and self.ps_overlay ~= nil then
            self.ps_overlay.root:MoveToFront()
        end
    end
    if visible then
        refresh(slot)
    end
end

function O.refresh()
    for slot in pairs(slots) do
        if slot.inst:IsValid() then
            refresh(slot)
        end
    end
end

function O.show(show)
    visible = show
    O.refresh()
end
