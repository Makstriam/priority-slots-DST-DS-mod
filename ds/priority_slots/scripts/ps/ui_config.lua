-- Mod settings screen: a key is set by pressing it instead of browsing a list.
-- Works in the main menu. If the mod was just enabled and the game was not restarted,
-- the usual arrows with the list of keys remain.
local G = GLOBAL
local PopupDialogScreen = G.require("screens/popupdialog")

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
    for _, other in ipairs(screen.ps_options) do
        if other.option.name ~= option.name and other.spinner:GetSelectedData() == data then
            return other.option.label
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
    buttons[#buttons + 1] = { text = "Cancel", cb = function() close() end }

    popup = PopupDialogScreen(option.label, "Press a key", buttons)
    popup.OnRawKey = PS.safe("config key", function(_, key, down)
        -- Wait for the release, otherwise the settings screen would get it.
        if down or IGNORED[key] then
            return
        end
        local choice = choice_for_key(option, key)
        local owner = choice ~= nil and used_by(screen, option, choice.data) or nil
        if choice == nil then
            popup.text:SetString("This key can't be used. Press another key")
        elseif owner ~= nil then
            popup.text:SetString(choice.description .. " is already used: " .. owner .. ". Press another key")
        else
            close(choice.data)
        end
    end)
    G.TheFrontEnd:PushScreen(popup)
end

-- A click on the option opens the popup. The spinner keeps the value and the look, only the arrows are gone.
local function make_clickable(screen, option, spinner)
    spinner.leftimage:Hide()
    spinner.rightimage:Hide()
    local on_control = spinner.OnControl
    spinner.OnControl = function(self, control, down)
        if control ~= G.CONTROL_ACCEPT then
            return on_control(self, control, down)
        elseif not down then
            ask_key(screen, option, function(data)
                spinner:SetSelected(data)
                spinner:Changed()
            end)
        end
        return true
    end
end

local function update(screen)
    screen.ps_options = {}
    for i, option in ipairs(screen.config or {}) do
        local spinner = screen.left_spinners[i]
        if spinner ~= nil and KEY_OPTIONS[option.name] then
            screen.ps_options[#screen.ps_options + 1] = { option = option, spinner = spinner }
            make_clickable(screen, option, spinner)
        end
    end
end

function PS.config.attach(screen)
    -- The game creates the spinners anew every time.
    local refresh = screen.RefreshOptions
    screen.RefreshOptions = function(...)
        refresh(...)
        update(screen)
    end
    update(screen)
end
