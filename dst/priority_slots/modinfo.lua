name = "Priority Slots - Tidy Inventory"
description = "Items return to their own slots.\n\nHold R + left click: bind an item to a slot.\nHold R + right click: remove the last binding.\nTap R: equip the previous item.\nX: put everything into its own slots.\n\nKeys can be changed in the mod settings."
author = "Makstriam"
version = "1.0.1"

api_version = 10
dst_compatible = true
dont_starve_compatible = false

client_only_mod = true
all_clients_require_mod = false

icon_atlas = "modicon.xml"
icon = "modicon.tex"

-- { game constant name without KEY_, label }
local KEYS = {
    { "A", "A" }, { "B", "B" }, { "C", "C" }, { "D", "D" }, { "E", "E" }, { "F", "F" }, { "G", "G" },
    { "H", "H" }, { "I", "I" }, { "J", "J" }, { "K", "K" }, { "L", "L" }, { "M", "M" }, { "N", "N" },
    { "O", "O" }, { "P", "P" }, { "Q", "Q" }, { "R", "R" }, { "S", "S" }, { "T", "T" }, { "U", "U" },
    { "V", "V" }, { "W", "W" }, { "X", "X" }, { "Y", "Y" }, { "Z", "Z" }, { "0", "0" }, { "1", "1" },
    { "2", "2" }, { "3", "3" }, { "4", "4" }, { "5", "5" }, { "6", "6" }, { "7", "7" }, { "8", "8" },
    { "9", "9" }, { "F1", "F1" }, { "F2", "F2" }, { "F3", "F3" }, { "F4", "F4" }, { "F5", "F5" },
    { "F6", "F6" }, { "F7", "F7" }, { "F8", "F8" }, { "F9", "F9" }, { "F10", "F10" }, { "F11", "F11" },
    { "F12", "F12" }, { "KP_0", "Num 0" }, { "KP_1", "Num 1" }, { "KP_2", "Num 2" }, { "KP_3", "Num 3" },
    { "KP_4", "Num 4" }, { "KP_5", "Num 5" }, { "KP_6", "Num 6" }, { "KP_7", "Num 7" },
    { "KP_8", "Num 8" }, { "KP_9", "Num 9" }, { "KP_PERIOD", "Num ." }, { "KP_DIVIDE", "Num /" },
    { "KP_MULTIPLY", "Num *" }, { "KP_MINUS", "Num -" }, { "KP_PLUS", "Num +" }, { "MINUS", "-" },
    { "EQUALS", "=" }, { "LEFTBRACKET", "[" }, { "RIGHTBRACKET", "]" }, { "SEMICOLON", ";" },
    { "PERIOD", "." }, { "SLASH", "/" }, { "BACKSLASH", "\\" }, { "INSERT", "Insert" },
    { "DELETE", "Delete" }, { "HOME", "Home" }, { "END", "End" }, { "PAGEUP", "Page Up" },
    { "PAGEDOWN", "Page Down" },
}

-- modinfo has no standard Lua functions (ipairs and so on).
local function key_options(options)
    options = options or {}
    for i = 1, #KEYS do
        options[#options + 1] = { data = KEYS[i][1], description = KEYS[i][2] }
    end
    return options
end

configuration_options = {
    {
        name = "bind_key",
        label = "Bind slots (hold)",
        hover = "Hold and click a slot: left click binds the item, right click removes the last binding.",
        options = key_options(),
        default = "R",
    },
    {
        name = "overlay_delay",
        label = "Slot icons delay",
        hover = "How long to hold the key before the slot icons appear.",
        options = {
            { description = "None", data = 0, hover = "Icons also flash when you tap the key." },
            { description = "Short", data = 0.12 },
            { description = "Long", data = 0.25 },
        },
        default = 0.12,
    },
    {
        name = "swap_key",
        label = "Previous item",
        hover = "Equips the item you held before.",
        options = key_options({
            { description = "Tap bind key", data = "TAP" },
            { description = "Disabled", data = "NONE" },
        }),
        default = "TAP",
    },
    {
        name = "sort_key",
        label = "Sort items",
        hover = "Puts all items into their own slots.",
        options = key_options({ { description = "Disabled", data = "NONE" } }),
        default = "X",
    },
}
