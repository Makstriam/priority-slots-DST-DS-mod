-- Log with the [PS] prefix, and a wrapper that keeps a mod error from crashing the game.
local G = GLOBAL

function PS.log(...)
    local parts = {}
    for i = 1, G.select("#", ...) do
        parts[i] = tostring((G.select(i, ...)))
    end
    print("[PS] " .. table.concat(parts, " "))
end

function PS.safe(label, fn)
    return function(...)
        local ok, err = G.pcall(fn, ...)
        if not ok then
            PS.log("ERROR in", label, err)
        end
    end
end

function PS.describe(item)
    return item ~= nil and (tostring(item.prefab) .. "#" .. tostring(item.GUID)) or "-"
end
