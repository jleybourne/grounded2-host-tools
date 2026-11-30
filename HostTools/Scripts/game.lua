-- Everything that touches Grounded 2 game objects lives here.
-- All functions must be called on the game thread (see U.game).
local U = require("util")

local G = {}

-- Per-player toggles, keyed by player name. Applied every tick by G.tick().
G.flags = {}       -- name -> { god = bool, food = bool, stamina = bool }
G.savedHealth = {} -- name -> { bCanDieFromDamage, bCanDieEver }

------------------------------------------------------------------------
-- Players
------------------------------------------------------------------------

function G.localPC()
    for _, pc in ipairs(FindAllOf("SurvivalPlayerController") or {}) do
        if U.valid(pc) and pc:IsLocalController() then return pc end
    end
    return nil
end

function G.isHost()
    local pc = G.localPC()
    if not pc then return false end
    local ok, auth = pcall(function() return pc:HasAuthority() end)
    return ok and auth == true
end

function G.playerName(pc)
    local ps = pc.PlayerState
    if U.valid(ps) then
        local name = U.str(ps:GetPlayerName())
        if name ~= "" then return name end
    end
    return "Player"
end

-- Returns a sorted list of { pc, name, isLocal }. Local player first.
function G.players()
    local list = {}
    for _, pc in ipairs(FindAllOf("SurvivalPlayerController") or {}) do
        if U.valid(pc) then
            list[#list + 1] = { pc = pc, name = G.playerName(pc), isLocal = pc:IsLocalController() }
        end
    end
    table.sort(list, function(a, b)
        if a.isLocal ~= b.isLocal then return a.isLocal end
        return a.name < b.name
    end)
    return list
end

function G.findPlayer(name)
    for _, p in ipairs(G.players()) do
        if p.name == name then return p end
    end
    return nil
end

function G.pawn(pc)
    if not U.valid(pc) then return nil end
    local pawn = pc.Pawn
    if U.valid(pawn) then return pawn end
    return nil
end

function G.cheats()
    local pc = G.localPC()
    if not pc then return nil end
    local cm = pc.CheatManager
    if U.valid(cm) then return cm end
    -- The bundled CheatManagerEnablerMod normally creates it on spawn.
    -- If it has not run yet, build one from the controller's own cheat class.
    local cls = pc.CheatClass
    if not U.valid(cls) then cls = StaticFindObject("/Script/Maine.SurvivalCheatManager") end
    if not U.valid(cls) then return nil end
    cm = StaticConstructObject(cls, pc)
    if U.valid(cm) then
        pc.CheatManager = cm
        return cm
    end
    return nil
end

-- Calls a cheat-manager function by name. Returns ok, message.
function G.cheat(fnName, ...)
    local cm = G.cheats()
    if not cm then return false, "Cheat manager unavailable" end
    local args = { ... }
    local ok, err = pcall(function() cm[fnName](cm, table.unpack(args)) end)
    if not ok then
        U.log("cheat %s failed: %s", fnName, tostring(err))
        return false, fnName .. " failed"
    end
    return true, fnName
end

------------------------------------------------------------------------
-- Per-player actions (host authority)
------------------------------------------------------------------------

local function healthOf(pawn) return pawn and pawn.HealthComponent end

function G.heal(pc)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    local hc = healthOf(pawn)
    if U.valid(hc) then hc:Restore() end
    if U.valid(pawn.SurvivalComponent) then pawn.SurvivalComponent:RestoreAll() end
    if U.valid(pawn.StaminaComponent) then pawn.StaminaComponent:Restore() end
    return true, "Healed " .. G.playerName(pc)
end

function G.revive(pc)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    local hc = healthOf(pawn)
    if not U.valid(hc) then return false, "No health component" end
    hc:Revive(pawn)
    hc:Restore()
    return true, "Revived " .. G.playerName(pc)
end

function G.kill(pc)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    local hc = healthOf(pawn)
    if not U.valid(hc) then return false, "No health component" end
    hc:ServerKill(false)
    return true, "Killed " .. G.playerName(pc)
end

local function location(actor)
    local l = actor:K2_GetActorLocation()
    return { X = l.X, Y = l.Y, Z = l.Z }
end

local ZERO_ROT = { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 }

function G.teleportTo(pc)
    local me = G.pawn(G.localPC())
    local them = G.pawn(pc)
    if not me or not them then return false, "No character" end
    local l = location(them)
    me:K2_TeleportTo({ X = l.X + 120.0, Y = l.Y, Z = l.Z + 40.0 }, ZERO_ROT)
    return true, "Teleported to " .. G.playerName(pc)
end

function G.bring(pc)
    local me = G.pawn(G.localPC())
    local them = G.pawn(pc)
    if not me or not them then return false, "No character" end
    local l = location(me)
    them:K2_TeleportTo({ X = l.X + 120.0, Y = l.Y, Z = l.Z + 40.0 }, ZERO_ROT)
    return true, "Brought " .. G.playerName(pc)
end

function G.kick(pc)
    if pc:IsLocalController() then return false, "You can't kick yourself" end
    local name = G.playerName(pc)
    pc:ClientReturnToMainMenuWithTextReason(FText("Removed from the game by the host"))
    return true, "Kicked " .. name
end

------------------------------------------------------------------------
-- Toggles
------------------------------------------------------------------------

function G.flag(name, key)
    local f = G.flags[name]
    return f ~= nil and f[key] == true
end

local function setGodRaw(pawn, name, on)
    local hc = healthOf(pawn)
    if not U.valid(hc) then return end
    if on then
        if not G.savedHealth[name] then
            G.savedHealth[name] = { hc.bCanDieFromDamage, hc.bCanDieEver }
        end
        hc.bCanDieFromDamage = false
        hc.bCanDieEver = false
    else
        local s = G.savedHealth[name]
        hc.bCanDieFromDamage = s and s[1] or true
        hc.bCanDieEver = s and s[2] or true
        G.savedHealth[name] = nil
    end
end

local function setFoodRaw(pawn, on)
    local sc = pawn.SurvivalComponent
    if not U.valid(sc) then return end
    sc:SetAllowCurrentFoodDecrease(not on)
    sc:SetAllowCurrentWaterDecrease(not on)
end

function G.setFlag(pc, key, on)
    local name = G.playerName(pc)
    G.flags[name] = G.flags[name] or {}
    G.flags[name][key] = on
    local pawn = G.pawn(pc)
    if pawn then
        if key == "god" then setGodRaw(pawn, name, on) end
        if key == "food" then setFoodRaw(pawn, on) end
    end
    local labels = { god = "God mode", food = "No hunger/thirst", stamina = "Infinite stamina" }
    return true, string.format("%s %s for %s", labels[key] or key, on and "ON" or "OFF", name)
end

-- While the menu is open the local player is always invulnerable.
-- On close, god mode stays only if it was toggled on in the menu.
G.menuOpen = false
function G.setMenuOpen(on)
    G.menuOpen = on
    if on then return end
    local pc = G.localPC()
    local pawn = G.pawn(pc)
    if pawn then
        local name = G.playerName(pc)
        if not G.flag(name, "god") then setGodRaw(pawn, name, false) end
    end
end

-- Re-applies toggles. Called on the game thread several times a second.
function G.tick()
    if next(G.flags) == nil and not G.menuOpen then return end
    for _, p in ipairs(G.players()) do
        local f = G.flags[p.name] or {}
        if p.isLocal and G.menuOpen then f = { god = true, food = f.food, stamina = f.stamina } end
        if next(f) ~= nil then
            local pawn = G.pawn(p.pc)
            if pawn then
                if f.god then
                    setGodRaw(pawn, p.name, true) -- new pawn after respawn
                    local hc = healthOf(pawn)
                    if U.valid(hc) and hc.CurrentDamage > 0 then hc:Restore() end
                end
                if f.food then
                    local sc = pawn.SurvivalComponent
                    if U.valid(sc) then
                        setFoodRaw(pawn, true)
                        sc:RestoreAll()
                    end
                end
                if f.frozen then G._holdFrozen(p, pawn) end
                if f.stamina then
                    local st = pawn.StaminaComponent
                    if U.valid(st) and st.CurrentStamina < st.MaxStamina then st:Restore() end
                end
            end
        end
    end
end


------------------------------------------------------------------------
-- Things to do to other players
------------------------------------------------------------------------

G.frozenAt = {} -- name -> location

function G.launch(pc)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    pawn:LaunchCharacter({ X = 0.0, Y = 0.0, Z = 2200.0 }, false, true)
    return true, "Launched " .. G.playerName(pc)
end

function G.hurt(pc, fraction)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    local hc = healthOf(pawn)
    if not U.valid(hc) then return false, "No health component" end
    local max = hc.MaxHealth
    local dmg = math.min(max - 1, hc.CurrentDamage + max * fraction)
    hc:SetCurrentDamage(dmg)
    return true, string.format("Hurt %s", G.playerName(pc))
end

function G.starve(pc)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    local sc = pawn.SurvivalComponent
    if not U.valid(sc) then return false, "No survival component" end
    sc:SetCurrentFood(0.0)
    sc:SetCurrentWater(0.0)
    return true, "Starved " .. G.playerName(pc)
end

function G.clearInventory(pc)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    local inv = pawn.InventoryComponent
    if not U.valid(inv) then return false, "No inventory" end
    inv:ServerRemoveAllItems()
    return true, "Cleared inventory of " .. G.playerName(pc)
end

function G.setFrozen(pc, on)
    local name = G.playerName(pc)
    local pawn = G.pawn(pc)
    if on and pawn then
        local l = pawn:K2_GetActorLocation()
        G.frozenAt[name] = { X = l.X, Y = l.Y, Z = l.Z }
    else
        G.frozenAt[name] = nil
    end
    G.flags[name] = G.flags[name] or {}
    G.flags[name].frozen = on
    return true, string.format("%s %s", on and "Froze" or "Unfroze", name)
end

-- Holds frozen players in place (called from G.tick).
local function holdFrozen(p, pawn)
    local at = G.frozenAt[p.name]
    if not at then return end
    local l = pawn:K2_GetActorLocation()
    local dx, dy, dz = l.X - at.X, l.Y - at.Y, l.Z - at.Z
    if dx * dx + dy * dy + dz * dz > 400 then
        pawn:K2_TeleportTo(at, { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 })
    end
end
G._holdFrozen = holdFrozen

------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------

G.itemCats = nil -- { { name, table, rows = { "Spear", ... } }, ... }

local function prettyCat(tableName)
    local n = tableName
    n = n:gsub("^Table_Items_", ""):gsub("^DT_Items_", ""):gsub("^Table_", ""):gsub("^DT_", "")
    n = n:gsub("_", " ")
    return n
end

function G.loadItems()
    if G.itemCats then return G.itemCats end
    local lib = StaticFindObject("/Script/Engine.Default__DataTableFunctionLibrary")
    local cats = {}
    for _, dt in ipairs(FindAllOf("DataTable") or {}) do
        local okS, sname = pcall(function() return U.str(dt.RowStruct:GetFName()) end)
        if okS and sname == "BaseItemData" then
            local rows = {}
            local okR = pcall(function()
                local out = {}
                lib:GetDataTableRowNames(dt, out)
                for i = 1, #out do rows[#rows + 1] = U.str(out[i]) end
            end)
            if okR and #rows > 0 then
                table.sort(rows)
                cats[#cats + 1] = { name = prettyCat(U.str(dt:GetFName())), table = dt, rows = rows }
            end
        end
    end
    -- Merge categories that share a display name (e.g. several Equipment tables).
    table.sort(cats, function(a, b) return a.name < b.name end)
    G.itemCats = cats
    U.log("loaded %d item tables", #cats)
    return cats
end

function G.giveItem(pc, cat, row, count)
    local pawn = G.pawn(pc)
    if not pawn then return false, "No character" end
    local inv = pawn.InventoryComponent
    if U.valid(inv) then
        local ok = pcall(function()
            inv:ServerCreateAndAddItem({ DataTable = cat.table, RowName = FName(row) }, count)
        end)
        if ok then return true, string.format("Gave %dx %s to %s", count, row, G.playerName(pc)) end
    end
    -- Fallback for the local player: the game's own cheat.
    if pc:IsLocalController() then
        local ok = G.cheat("GiveItem", row, count)
        if ok then return true, string.format("Gave %dx %s", count, row) end
    end
    return false, "Could not give " .. row
end

return G
