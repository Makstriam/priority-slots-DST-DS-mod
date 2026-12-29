-- Mod settings screen: a key is set by pressing it instead of browsing a list.
-- Works in the main menu. If the mod was just enabled and the game was not restarted,
-- the usual arrows with the list of keys remain.
local G = GLOBAL
local TEMPLATES = require("widgets/redux/templates")
local PopupDialogScreen = require("screens/redux/popupdialog")

local KEY_OPTIONS = { bind_key = true, swap_key = true, sort_key = true }
local IGNORED = { [G.KEY_ESCAPE] = true, [G.KEY_ENTER] = true }

PS.config = {}

local function key_code(data)
    return G.rawget(G, "KEY_" .. tostring(data))
end

local function choice_for_key(option, key)
    for _, choice in ipairs(option.options) do
        if key_code(choice.data) == key then
            return choice
        end
    end
end

-- Another action of the mod that already uses this key.
local function used_by(screen, option, data)
    for _, other in ipairs(screen.options) do
        if KEY_OPTIONS[other.name] and other.name ~= option.name and other.value == data then
            return other.label
        end
    end
end

local function ask_key(screen, option, choose)
    local popup
    local function close(data)
        G.TheFrontEnd:PopScreen(popup)
        if data ~= nil then
            choose(data)
        end
    end

    local buttons = {}
    for _, choice in ipairs(option.options) do
        -- Choices that are not keys: "Disabled", "Tap bind key".
        if key_code(choice.data) == nil then
            buttons[#buttons + 1] = { text = choice.description, cb = function() close(choice.data) end }
        end
    end
    buttons[#buttons + 1] = { text = "Cancel", cb = function() close() end, controller_control = G.CONTROL_CANCEL }

    popup = PopupDialogScreen(option.label, "Press a key", buttons)
    popup.OnRawKey = PS.safe("config key", function(_, key, down)
        -- Wait for the release, otherwise the settings screen would get it.
        if down or IGNORED[key] then
            return
        end
        local choice = choice_for_key(option, key)
        local owner = choice ~= nil and used_by(screen, option, choice.data) or nil
        if choice == nil then
            popup.dialog.body:SetString("This key can't be used. Press another key")
        elseif owner ~= nil then
            popup.dialog.body:SetString(choice.description .. " is already used: " .. owner .. ". Press another key")
        else
            close(choice.data)
        end
    end)
    G.TheFrontEnd:PushScreen(popup)
end

local function add_button(screen, widget)
    local row, spinner = widget.opt, widget.opt.spinner
    local option = row.data.option
    local button = row:AddChild(TEMPLATES.StandardButton(PS.safe("config button", function()
        ask_key(screen, option, function(data)
            spinner:SetSelected(data)
        end)
    end), "", { 200, 38 }))
    button:SetPosition(spinner:GetPosition():Get())
    button:SetTextSize(22)
    row.focus_forward = button

    local function show_value()
        button:SetText((spinner:GetSelectedText()))
    end
    -- The spinner still holds the value but is hidden: the button repeats its text.
    local update_text = spinner.UpdateText
    spinner.UpdateText = function(...)
        update_text(...)
        show_value()
    end
    spinner:Hide()
    spinner.Show = function() end
    show_value()
end

function PS.config.attach(screen)
    for _, widget in ipairs(screen.options_scroll_list:GetListWidgets()) do
        local data = widget.opt.data
        if data ~= nil and KEY_OPTIONS[data.option.name] then
            add_button(screen, widget)
        end
    end
end
