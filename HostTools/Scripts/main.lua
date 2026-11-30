-- Grounded 2 Host Tools: an in-game host menu.
-- F7 opens/closes. Up/Down (or Numpad 8/2) select, Left/Right (Numpad 4/6) change values,
-- Enter (Numpad 5) runs, Backspace goes back. PageUp/PageDown scroll long lists.
local U = require("util")
local G = require("game")
local UI = require("ui")

local VERSION = "0.2.0"

local open = false
local stack = {}          -- { page = fn, args = {...}, sel = 1 }
local status, statusUntil = "", 0
local giveQty = 1
local timeHour = 12
local timeSpeed = 1.0
local setOpen -- defined below; forward-declared so pages can close the menu
local QTYS = { 1, 5, 10, 25, 50, 100, 250, 999 }

local function setStatus(ok, msg)
    status = (ok and "" or "! ") .. tostring(msg or "")
    statusUntil = os.clock() + 4
end

local function run(fn)
    local ok, a, b = pcall(fn)
    if not ok then setStatus(false, "Error: " .. tostring(a)); U.log("%s", tostring(a)); return end
    if a ~= nil then setStatus(a, b) end
end

------------------------------------------------------------------------
-- Pages. Each returns { title = string, items = { ... } }.
-- Item kinds: action (run), page (open), toggle (get/set), number (get/left/right), info.
------------------------------------------------------------------------

local Pages = {}

local function hostOnly(item)
    if not G.isHost() then item.disabled = true end
    return item
end

function Pages.main()
    local host = G.isHost()
    return {
        title = host and ("Host Tools " .. VERSION) or ("Host Tools " .. VERSION .. "  (not hosting)"),
        items = {
            { kind = "page", label = "Players", page = Pages.players },
            { kind = "page", label = "Give items (me)", page = Pages.giveCats, args = { "__me" } },
            { kind = "page", label = "Party", page = Pages.party },
            { kind = "page", label = "World and time", page = Pages.world },
            { kind = "page", label = "Unlocks and progress", page = Pages.unlocks },
            { kind = "page", label = "Movement and cheats (me)", page = Pages.me },
            { kind = "action", label = "Close menu", run = function() setOpen(false) end },
        },
    }
end

function Pages.players()
    local items = {}
    for _, p in ipairs(G.players()) do
        local tag = p.isLocal and "  (you)" or ""
        local flags = {}
        if G.flag(p.name, "god") then flags[#flags + 1] = "god" end
        if G.flag(p.name, "food") then flags[#flags + 1] = "fed" end
        if G.flag(p.name, "stamina") then flags[#flags + 1] = "stam" end
        local f = #flags > 0 and ("  [" .. table.concat(flags, ",") .. "]") or ""
        items[#items + 1] = { kind = "page", label = p.name .. tag .. f, page = Pages.player, args = { p.name } }
    end
    if #items == 0 then items[1] = { kind = "info", label = "No players found (load into a world)" } end
    return { title = "Players (" .. #items .. ")", items = items }
end

function Pages.player(name)
    local p = G.findPlayer(name)
    if not p then return { title = name, items = { { kind = "info", label = "Player left the game" } } } end
    local function with(fn) return function() local q = G.findPlayer(name); if not q then return false, "Player left" end return fn(q.pc) end end
    local items = {
        hostOnly({ kind = "toggle", label = "God mode", get = function() return G.flag(name, "god") end,
            set = function(v) return with(function(pc) return G.setFlag(pc, "god", v) end)() end }),
        hostOnly({ kind = "toggle", label = "No hunger / thirst", get = function() return G.flag(name, "food") end,
            set = function(v) return with(function(pc) return G.setFlag(pc, "food", v) end)() end }),
        hostOnly({ kind = "toggle", label = "Infinite stamina", get = function() return G.flag(name, "stamina") end,
            set = function(v) return with(function(pc) return G.setFlag(pc, "stamina", v) end)() end }),
        hostOnly({ kind = "action", label = "Heal fully (health, food, water, stamina)", run = with(G.heal) }),
        hostOnly({ kind = "action", label = "Revive", run = with(G.revive) }),
        hostOnly({ kind = "page", label = "Give items...", page = Pages.giveCats, args = { name } }),
    }
    if not p.isLocal then
        items[#items + 1] = { kind = "action", label = "Teleport to them", run = with(G.teleportTo) }
        items[#items + 1] = hostOnly({ kind = "action", label = "Bring them to me", run = with(G.bring) })
        items[#items + 1] = hostOnly({ kind = "action", label = "Kill", run = with(G.kill) })
        items[#items + 1] = hostOnly({ kind = "action", label = "Kick", run = with(G.kick) })
    end
    return { title = "Player: " .. name, items = items }
end

local function qtyItem()
    return { kind = "number", label = "Quantity", get = function() return tostring(giveQty) end,
        step = function(d)
            local idx = 1
            for i, q in ipairs(QTYS) do if q == giveQty then idx = i end end
            giveQty = QTYS[U.clamp(idx + d, 1, #QTYS)]
        end }
end

function Pages.giveCats(target)
    local items = { qtyItem() }
    for _, cat in ipairs(G.loadItems()) do
        items[#items + 1] = { kind = "page", label = string.format("%s  (%d)", cat.name, #cat.rows), page = Pages.giveItems, args = { target, cat } }
    end
    local who = target == "__me" and "me" or target
    return { title = "Give items to " .. who, items = items }
end

function Pages.giveItems(target, cat)
    local items = { qtyItem() }
    for _, row in ipairs(cat.rows) do
        items[#items + 1] = hostOnly({ kind = "action", label = row, run = function()
            local pc
            if target == "__me" then pc = G.localPC() else local p = G.findPlayer(target); pc = p and p.pc end
            if not pc then return false, "Player not found" end
            return G.giveItem(pc, cat, row, giveQty)
        end })
    end
    return { title = cat.name .. "  (give " .. giveQty .. ")", items = items }
end

function Pages.party()
    local function all(fn, verb)
        return function()
            local n = 0
            for _, p in ipairs(G.players()) do if fn(p.pc) then n = n + 1 end end
            return true, string.format("%s %d players", verb, n)
        end
    end
    return { title = "Party", items = {
        hostOnly({ kind = "action", label = "Teleport everyone to me", run = function() return G.cheat("TeleportPartyToMe") end }),
        hostOnly({ kind = "action", label = "Heal everyone", run = all(G.heal, "Healed") }),
        hostOnly({ kind = "action", label = "Revive everyone", run = all(G.revive, "Revived") }),
        hostOnly({ kind = "action", label = "God mode ON for everyone", run = all(function(pc) return G.setFlag(pc, "god", true) end, "God mode on for") }),
        hostOnly({ kind = "action", label = "God mode OFF for everyone", run = all(function(pc) return G.setFlag(pc, "god", false) end, "God mode off for") }),
        hostOnly({ kind = "action", label = "Recover dropped backpacks", run = function() return G.cheat("RecoverBackpacks") end }),
        hostOnly({ kind = "action", label = "Complete active party quests", run = function() return G.cheat("CompleteActivePartyQuests", false) end }),
        hostOnly({ kind = "action", label = "Repair all items", run = function() return G.cheat("RepairAllItems") end }),
    } }
end

function Pages.world()
    return { title = "World and time", items = {
        { kind = "number", label = "Hour", get = function() return string.format("%02d:00", timeHour) end,
            step = function(d) timeHour = (timeHour + d) % 24 end },
        hostOnly({ kind = "action", label = "Set time to that hour", run = function() return G.cheat("SetTime", timeHour, false) end }),
        hostOnly({ kind = "action", label = "Set and lock time at that hour", run = function() return G.cheat("SetTime", timeHour, true) end }),
        { kind = "number", label = "Time speed", get = function() return string.format("x%.2g", timeSpeed) end,
            step = function(d)
                local v = { 0, 0.25, 0.5, 1, 2, 5, 10, 30, 60 }
                local idx = 4
                for i, s in ipairs(v) do if s == timeSpeed then idx = i end end
                timeSpeed = v[U.clamp(idx + d, 1, #v)]
            end },
        hostOnly({ kind = "action", label = "Apply time speed", run = function() return G.cheat("TimeSpeed", timeSpeed) end }),
        hostOnly({ kind = "action", label = "Skip 6 hours", run = function() return G.cheat("AdvanceTimeByHours", 6) end }),
        hostOnly({ kind = "action", label = "Kill all spawned creatures", run = function() return G.cheat("KillAllSpawnedCreatures") end }),
        hostOnly({ kind = "action", label = "Respawn foliage and resources", run = function() return G.cheat("ForceRespawnFoliage") end }),
        hostOnly({ kind = "action", label = "End current wave / raid", run = function() return G.cheat("ForceEndWave") end }),
        hostOnly({ kind = "action", label = "Reveal whole map", run = function() return G.cheat("RevealMapFogOfWar") end }),
    } }
end

function Pages.unlocks()
    local function c(label, fn, ...) local a = { ... }; return hostOnly({ kind = "action", label = label, run = function() return G.cheat(fn, table.unpack(a)) end }) end
    return { title = "Unlocks and progress", items = {
        c("Unlock all recipes", "UnlockAllRecipes", 0),
        c("Unlock all tech trees", "UnlockAllTechTrees"),
        c("Unlock all tech tree recipes", "UnlockAllTechTreeRecipes"),
        c("Research all items", "ResearchAllItems"),
        c("Unlock all perks", "UnlockAllPerks"),
        c("Unlock all key items", "UnlockAllKeyItems"),
        c("Discover all points of interest", "UnlockAllPOIs"),
        c("Add 1000 science", "AddScience", 1000),
        c("Add 10 personal upgrade points", "AddPersonalUpgradePoints", 10),
        c("Add 10 party upgrade points", "AddPartyUpgradePoints", 10),
        c("Build all placed blueprints", "BuildAllBuildings"),
    } }
end

function Pages.me()
    local cheatFlags = Pages._meFlags or {}
    Pages._meFlags = cheatFlags
    local function tog(label, key, onFn, offFn)
        return hostOnly({ kind = "toggle", label = label, get = function() return cheatFlags[key] == true end,
            set = function(v)
                cheatFlags[key] = v
                if v then return G.cheat(onFn) end
                return G.cheat(offFn)
            end })
    end
    return { title = "Movement and cheats (me)", items = {
        tog("Fly", "fly", "Fly", "Walk"),
        tog("Ghost (fly through walls)", "ghost", "Ghost", "Walk"),
        hostOnly({ kind = "action", label = "One-hit kills (toggle)", run = function() return G.cheat("InfiniteDamage") end }),
        hostOnly({ kind = "action", label = "Full restore", run = function() return G.cheat("FullRestore") end }),
        hostOnly({ kind = "action", label = "Tame nearest creature", run = function() return G.cheat("TameNearest") end }),
        { kind = "action", label = "Toggle HUD", run = function() return G.cheat("ToggleHUD") end },
    } }
end

------------------------------------------------------------------------
-- Navigation and rendering
------------------------------------------------------------------------

local function current()
    local top = stack[#stack]
    if not top then return nil, nil end
    local ok, page = pcall(top.page, table.unpack(top.args or {}))
    if not ok then
        U.log("page error: %s", tostring(page))
        page = { title = "Error", items = { { kind = "info", label = tostring(page) } } }
    end
    top.sel = U.clamp(top.sel or 1, 1, math.max(1, #page.items))
    return top, page
end

local function itemCells(it)
    local label, value, color = it.label or "", "", nil
    if it.kind == "page" then value = ">" ; color = UI.C.hint end
    if it.kind == "toggle" then
        local on = it.get()
        value = on and "ON" or "OFF"
        color = on and UI.C.on or UI.C.off
    end
    if it.kind == "number" then value = "<  " .. it.get() .. "  >" end
    if it.kind == "info" then color = UI.C.hint end
    return label, value, color
end

local function render()
    if not open then return end
    local top, page = current()
    if not top then return end
    local crumbs = {}
    for _, s in ipairs(stack) do crumbs[#crumbs + 1] = s.title or "?" end
    top.title = page.title
    crumbs[#crumbs] = page.title
    local model = { crumb = table.concat(crumbs, "   /   "), rows = {} }
    local visible = UI.ROWS
    local first = 1
    if top.sel > visible then first = top.sel - visible + 1 end
    for i = first, math.min(#page.items, first + visible - 1) do
        local it = page.items[i]
        local label, value, color = itemCells(it)
        model.rows[#model.rows + 1] = { label = label, value = value, valueColor = color,
            selected = (i == top.sel), disabled = it.disabled }
    end
    if os.clock() < statusUntil and status ~= "" then
        model.status = status
        model.statusColor = status:sub(1, 2) == "! " and UI.C.bad or UI.C.good
    else
        local more = #page.items > visible and string.format("   (%d more, PgUp/PgDn)", #page.items - visible) or ""
        model.status = string.format("%d / %d%s", top.sel, #page.items, more)
        model.statusColor = UI.C.hint
    end
    UI.render(model)
end

local function move(d)
    local top, page = current()
    if not top then return end
    local n = #page.items
    if n == 0 then return end
    top.sel = ((top.sel - 1 + d) % n) + 1
end

local function activate()
    local top, page = current()
    if not top then return end
    local it = page.items[top.sel]
    if not it then return end
    if it.disabled then setStatus(false, "Only the host can do that"); return end
    if it.kind == "page" then
        stack[#stack + 1] = { page = it.page, args = it.args or {}, sel = 1 }
    elseif it.kind == "action" then
        run(it.run)
    elseif it.kind == "toggle" then
        run(function() return it.set(not it.get()) end)
    elseif it.kind == "number" then
        it.step(1)
    end
end

local function change(d)
    local top, page = current()
    if not top then return end
    local it = page.items[top.sel]
    if it and it.kind == "number" then it.step(d)
    elseif it and it.kind == "toggle" and not it.disabled then run(function() return it.set(d > 0) end)
    else move(d * 10) end
end

setOpen = function(on)
    open = on
    if on then
        if not UI.valid() then UI.build() end
        stack = { { page = Pages.main, args = {}, sel = 1 } }
    end
    G.setMenuOpen(on)
    UI.show(on, G.localPC())
    render()
end

local function back()
    if #stack > 1 then stack[#stack] = nil else setOpen(false) end
end

local function toggleMenu() setOpen(not open) end

-- Key handlers run off the game thread; marshal everything onto it.
local function bind(key, fn, needsOpen)
    RegisterKeyBind(key, function()
        U.game(function()
            if needsOpen and not open then return end
            fn()
            render()
        end)
    end)
end

bind(Key.F7, toggleMenu, false)
bind(Key.UP_ARROW, function() move(-1) end, true)
bind(Key.DOWN_ARROW, function() move(1) end, true)
bind(Key.NUM_EIGHT, function() move(-1) end, true)
bind(Key.NUM_TWO, function() move(1) end, true)
bind(Key.LEFT_ARROW, function() change(-1) end, true)
bind(Key.RIGHT_ARROW, function() change(1) end, true)
bind(Key.NUM_FOUR, function() change(-1) end, true)
bind(Key.NUM_SIX, function() change(1) end, true)
bind(Key.PAGE_UP, function() move(-10) end, true)
bind(Key.PAGE_DOWN, function() move(10) end, true)
bind(Key.RETURN, activate, true)
bind(Key.NUM_FIVE, activate, true)
bind(Key.BACKSPACE, back, true)
bind(Key.ESCAPE, function() setOpen(false) end, true)

-- Toggles (god mode etc.) re-apply several times a second; menu refreshes too.
LoopAsync(250, function()
    U.game(function()
        G.tick()
        if open then
            UI.keepFocus(G.localPC())
            render()
        end
    end)
    return false
end)

-- Widgets die on map change; drop our reference so the next F7 rebuilds.
RegisterInitGameStatePostHook(function()
    U.game(function()
        UI.destroy()
        G.itemCats = nil
        open = false
    end)
end)

U.log("Host Tools %s loaded. Press F7 in game.", VERSION)
