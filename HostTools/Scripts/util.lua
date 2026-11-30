-- Small helpers shared by the Host Tools scripts.
local U = {}

function U.log(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    print("[HostTools] " .. (ok and msg or tostring(fmt)) .. "\n")
end

-- True when an Unreal object reference is usable.
function U.valid(o)
    if o == nil then return false end
    local ok, res = pcall(function() return o:IsValid() end)
    return ok and res == true
end

-- Converts FString / FText / FName / RemoteUnrealParam to a Lua string.
function U.str(v)
    if v == nil then return "" end
    local t = type(v)
    if t == "string" then return v end
    if t == "number" or t == "boolean" then return tostring(v) end
    local ok, r = pcall(function() return v:ToString() end)
    if ok and type(r) == "string" then return r end
    ok, r = pcall(function() return v:get():ToString() end)
    if ok and type(r) == "string" then return r end
    return tostring(v)
end

-- Runs fn on the game thread, logging (not throwing) any error.
function U.game(fn)
    ExecuteInGameThread(function()
        local ok, err = pcall(fn)
        if not ok then U.log("error: %s", tostring(err)) end
    end)
end

-- Calls fn, returns true/false instead of throwing.
function U.try(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then U.log("call failed: %s", tostring(err)) end
    return ok
end

function U.clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

return U
