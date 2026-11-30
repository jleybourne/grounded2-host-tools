-- Grounded 2 Host Tools: an in-game host menu.
-- F7 opens/closes. Q/E switch tabs. Up/Down select, Left/Right change values,
-- Enter runs, Backspace goes back, Esc closes. The mouse works too (hover + click).
local U = require("util")
local G = require("game")
local UI = require("ui")

local VERSION = "0.3.0"

local open = false
local tab = 1
local stack = {}          -- pages within the current tab: { page, args, sel }
local status, statusOk, statusUntil = "", true, 0
local giveQty = 1
local timeHour = 12
local timeSpeed = 1.0
local meFlags = {}
local QTYS = { 1, 5, 10, 25, 50, 100, 250, 999 }
local setOpen -- forward-declared

local function setStatus(ok, msg)
    status, statusOk, statusUntil = tostring(msg or ""), ok ~= false, os.clock() + 4
end

local function run(fn)
    local ok, a, b = pcall(fn)
    if not ok then setStatus(false, "Error: " .. tostring(a)); U.log("%s", tostring(a)); return end
    if a ~= nil then setStatus(a, b) end
end

------------------------------------------------------------------------
-- Item helpers. Kinds: heading, action, page, toggle, number, info.
------------------------------------------------------------------------

local function H(label) return { kind = "heading", label = label } end

local function host(item)
    if not G.isHost() then item.disabled = true end
    return item
end

local function act(label, fn, opts)
    local it = { kind = "action", label = label, run = fn }
    if opts then for k, v in pairs(opts) do it[k] = v end end
    return host(it)
end

local function cheat(label, name, ...)
    local a = { ... }
    return act(label, function() return G.cheat(name, table.unpack(a)) end)
end

------------------------------------------------------------------------
-- Pages
------------------------------------------------------------------------

local Pages = {}

function Pages.players()
    local items = { H("In this game") }
    for _, p in ipairs(G.players()) do
        local tags = {}
        if G.flag(p.name, "god") then tags[#tags + 1] = "god" end
        if G.flag(p.name, "frozen") then tags[#tags + 1] = "frozen" end
        if G.flag(p.name, "food") then tags[#tags + 1] = "fed" end
        if G.flag(p.name, "stamina") then tags[#tags + 1] = "stamina" end
        items[#items + 1] = { kind = "page", label = p.name .. (p.isLocal and "  (you)" or ""),
            value = #tags > 0 and table.concat(tags, " ") or nil, page = Pages.player, args = { p.name } }
    end
    if #items == 1 then items[2] = { kind = "info", label = "No players yet. Load into a world first." } end
    return { title = "Players", items = items }
end

function Pages.player(name)
    local p = G.findPlayer(name)
    if not p then return { title = name, items = { { kind = "info", label = "That player has left the game." } } } end
    local function with(fn, ...)
        local a = { ... }
        return function()
            local q = G.findPlayer(name)
            if not q then return false, "Player left" end
            return fn(q.pc, table.unpack(a))
        end
    end
    local function flag(label, key, setter)
        return host({ kind = "toggle", label = label, get = function() return G.flag(name, key) end,
            set = function(v) return with(setter or function(pc, on) return G.setFlag(pc, key, on) end, v)() end })
    end
    local items = {
        H("Protect"),
        flag("God mode", "god"),
        flag("No hunger or thirst", "food"),
        flag("Infinite stamina", "stamina"),
        act("Heal fully", with(G.heal)),
        act("Revive", with(G.revive)),
        H("Give"),
        host({ kind = "page", label = "Give items", page = Pages.giveCats, args = { name } }),
    }
    if not p.isLocal then
        local more = {
            H("Move"),
            { kind = "action", label = "Teleport to them", run = with(G.teleportTo) },
            act("Bring them to me", with(G.bring)),
            flag("Freeze in place", "frozen", function(pc, on) return G.setFrozen(pc, on) end),
            act("Launch into the air", with(G.launch)),
            H("Troll"),
            act("Hurt (25%)", with(G.hurt, 0.25)),
            act("Starve and dehydrate", with(G.starve)),
            act("Clear inventory", with(G.clearInventory), { danger = true }),
            act("Kill", with(G.kill), { danger = true }),
            act("Kick from game", with(G.kick), { danger = true }),
        }
        for _, it in ipairs(more) do items[#items + 1] = it end
    end
    return { title = name, items = items }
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
    local who = target == "__me" and "you" or target
    local items = { H("Giving to " .. who), qtyItem(), H("Categories") }
    for _, cat in ipairs(G.loadItems()) do
        items[#items + 1] = { kind = "page", label = cat.name, value = tostring(#cat.rows), page = Pages.giveItems, args = { target, cat } }
    end
    return { title = "Items", items = items }
end

function Pages.giveItems(target, cat)
    local items = { qtyItem(), H(cat.name) }
    for _, row in ipairs(cat.rows) do
        items[#items + 1] = act(row, function()
            local pc
            if target == "__me" then pc = G.localPC() else local p = G.findPlayer(target); pc = p and p.pc end
            if not pc then return false, "Player not found" end
            return G.giveItem(pc, cat, row, giveQty)
        end)
    end
    return { title = cat.name, items = items }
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
        H("Everyone"),
        cheat("Teleport everyone to me", "TeleportPartyToMe"),
        act("Heal everyone", all(G.heal, "Healed")),
        act("Revive everyone", all(G.revive, "Revived")),
        act("God mode on for everyone", all(function(pc) return G.setFlag(pc, "god", true) end, "God mode on for")),
        act("God mode off for everyone", all(function(pc) return G.setFlag(pc, "god", false) end, "God mode off for")),
        H("Progress"),
        cheat("Recover dropped backpacks", "RecoverBackpacks"),
        cheat("Complete active party quests", "CompleteActivePartyQuests", false),
        cheat("Repair all items", "RepairAllItems"),
    } }
end

function Pages.world()
    return { title = "World", items = {
        H("Time"),
        { kind = "number", label = "Hour", get = function() return string.format("%02d:00", timeHour) end,
            step = function(d) timeHour = (timeHour + d) % 24 end },
        act("Set time to that hour", function() return G.cheat("SetTime", timeHour, false) end),
        act("Set and lock time", function() return G.cheat("SetTime", timeHour, true) end),
        { kind = "number", label = "Time speed", get = function() return string.format("x%g", timeSpeed) end,
            step = function(d)
                local v = { 0, 0.25, 0.5, 1, 2, 5, 10, 30, 60 }
                local idx = 4
                for i, s in ipairs(v) do if s == timeSpeed then idx = i end end
                timeSpeed = v[U.clamp(idx + d, 1, #v)]
            end },
        act("Apply time speed", function() return G.cheat("TimeSpeed", timeSpeed) end),
        cheat("Skip 6 hours", "AdvanceTimeByHours", 6),
        H("World"),
        cheat("Kill all spawned creatures", "KillAllSpawnedCreatures"),
        cheat("Respawn foliage and resources", "ForceRespawnFoliage"),
        cheat("End current wave or raid", "ForceEndWave"),
        cheat("Reveal whole map", "RevealMapFogOfWar"),
    } }
end

function Pages.unlocks()
    return { title = "Unlocks", items = {
        H("Crafting"),
        cheat("Unlock all recipes", "UnlockAllRecipes", 0),
        cheat("Unlock all tech trees", "UnlockAllTechTrees"),
        cheat("Unlock all tech tree recipes", "UnlockAllTechTreeRecipes"),
        cheat("Research all items", "ResearchAllItems"),
        H("Progress"),
        cheat("Unlock all perks", "UnlockAllPerks"),
        cheat("Unlock all key items", "UnlockAllKeyItems"),
        cheat("Discover all points of interest", "UnlockAllPOIs"),
        cheat("Add 1000 science", "AddScience", 1000),
        cheat("Add 10 personal upgrade points", "AddPersonalUpgradePoints", 10),
        cheat("Add 10 party upgrade points", "AddPartyUpgradePoints", 10),
        cheat("Build all placed blueprints", "BuildAllBuildings"),
    } }
end

function Pages.me()
    local me = G.localPC()
    local myName = me and G.playerName(me) or ""
    local function tog(label, key, onFn, offFn)
        return host({ kind = "toggle", label = label, get = function() return meFlags[key] == true end,
            set = function(v) meFlags[key] = v; return G.cheat(v and onFn or offFn) end })
    end
    local function flag(label, key)
        return host({ kind = "toggle", label = label, get = function() return G.flag(myName, key) end,
            set = function(v) local pc = G.localPC(); if not pc then return false, "No player" end; return G.setFlag(pc, key, v) end })
    end
    return { title = "Me", items = {
        H("Survival"),
        flag("God mode", "god"),
        flag("No hunger or thirst", "food"),
        flag("Infinite stamina", "stamina"),
        cheat("Full restore", "FullRestore"),
        H("Movement"),
        tog("Fly", "fly", "Fly", "Walk"),
        tog("Ghost (through walls)", "ghost", "Ghost", "Walk"),
        H("Combat and pets"),
        cheat("One-hit kills (toggle)", "InfiniteDamage"),
        cheat("Tame nearest creature", "TameNearest"),
        host({ kind = "page", label = "Give myself items", page = Pages.giveCats, args = { "__me" } }),
        H("Display"),
        { kind = "action", label = "Toggle game HUD", run = function() return G.cheat("ToggleHUD") end },
    } }
end

local TABS = {
    { name = "Players", page = Pages.players },
    { name = "Me", page = Pages.me },
    { name = "Party", page = Pages.party },
    { name = "World", page = Pages.world },
    { name = "Unlocks", page = Pages.unlocks },
    { name = "Items", page = Pages.giveCats, args = { "__me" } },
}

------------------------------------------------------------------------
-- Navigation
------------------------------------------------------------------------

local view = { first = 1, page = nil } -- last rendered window, for mouse mapping

local function selectable(it) return it ~= nil and it.kind ~= "heading" end

local function current()
    local top = stack[#stack]
    if not top then return nil, nil end
    local ok, page = pcall(top.page, table.unpack(top.args or {}))
    if not ok then
        U.log("page error: %s", tostring(page))
        page = { title = "Error", items = { { kind = "info", label = tostring(page) } } }
    end
    local n = #page.items
    top.sel = U.clamp(top.sel or 1, 1, math.max(1, n))
    if not selectable(page.items[top.sel]) then
        for i = top.sel, n do if selectable(page.items[i]) then top.sel = i; break end end
    end
    return top, page
end

local function openTab(i)
    tab = ((i - 1) % #TABS) + 1
    stack = { { page = TABS[tab].page, args = TABS[tab].args or {}, sel = 1 } }
end

local function move(d)
    local top, page = current()
    if not top then return end
    local n = #page.items
    if n == 0 then return end
    local dir = d > 0 and 1 or -1
    local s = top.sel
    for _ = 1, math.abs(d) do
        local nxt = s + dir
        while nxt >= 1 and nxt <= n and not selectable(page.items[nxt]) do nxt = nxt + dir end
        if nxt < 1 or nxt > n then
            if math.abs(d) == 1 then -- single steps wrap around
                nxt = dir > 0 and 1 or n
                while nxt >= 1 and nxt <= n and not selectable(page.items[nxt]) do nxt = nxt + dir end
                if nxt >= 1 and nxt <= n then s = nxt end
            end
            break
        end
        s = nxt
    end
    top.sel = s
end

local function activateItem(it)
    if not it or it.kind == "heading" or it.kind == "info" then return end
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

local function activate()
    local top, page = current()
    if top then activateItem(page.items[top.sel]) end
end

local function change(d)
    local top, page = current()
    if not top then return end
    local it = page.items[top.sel]
    if it and it.kind == "number" then it.step(d)
    elseif it and it.kind == "toggle" and not it.disabled then run(function() return it.set(d > 0) end)
    else move(d * 10) end
end

local function back()
    if #stack > 1 then stack[#stack] = nil else setOpen(false) end
end

------------------------------------------------------------------------
-- Render
------------------------------------------------------------------------

local function render()
    if not open then return end
    local top, page = current()
    if not top then return end
    local n, visible = #page.items, UI.ROWS
    local first = (view.page == top) and view.first or 1
    if top.sel < first then first = top.sel end
    if top.sel > first + visible - 1 then first = top.sel - visible + 1 end
    if first > 1 and first == top.sel and page.items[first - 1] and page.items[first - 1].kind == "heading" then
        first = first - 1 -- keep a section heading visible above its first row
    end
    first = U.clamp(first, 1, math.max(1, n - visible + 1))
    view.first, view.page = first, top

    local rows = {}
    for i = first, math.min(n, first + visible - 1) do
        local it = page.items[i]
        local value = it.value
        if it.kind == "number" then value = "<  " .. it.get() .. "  >" end
        rows[#rows + 1] = {
            heading = it.kind == "heading", kind = it.kind, label = it.label, value = value,
            on = it.kind == "toggle" and it.get() or false,
            selected = i == top.sel, disabled = it.disabled, danger = it.danger,
        }
    end

    local tabNames = {}
    for i, t in ipairs(TABS) do tabNames[i] = t.name end

    local role = "OFFLINE"
    if G.localPC() then role = G.isHost() and "HOST" or "GUEST" end

    local st, sc
    if os.clock() < statusUntil and status ~= "" then
        st, sc = status, statusOk and UI.C.good or UI.C.bad
    else
        local crumbs = {}
        for i, s in ipairs(stack) do
            if i > 1 then
                local ok, pg = pcall(s.page, table.unpack(s.args or {}))
                crumbs[#crumbs + 1] = ok and pg.title or "?"
            end
        end
        st = #crumbs > 0 and (TABS[tab].name .. "  /  " .. table.concat(crumbs, "  /  ") .. "      Backspace to go back")
            or ("Host Tools " .. VERSION)
        sc = UI.C.muted
    end

    UI.render({
        role = role, tabs = tabNames, tab = tab, rows = rows,
        above = first - 1, below = math.max(0, n - (first + visible - 1)),
        status = st, statusColor = sc,
    })
end

------------------------------------------------------------------------
-- Open / close and input
------------------------------------------------------------------------

setOpen = function(on)
    open = on
    if on then
        if not UI.valid() then UI.build() end
        if #stack == 0 then openTab(tab) end
    end
    G.setMenuOpen(on)
    UI.show(on, G.localPC())
    render()
end

local function bind(key, fn, needsOpen)
    RegisterKeyBind(key, function()
        U.game(function()
            if needsOpen and not open then return end
            fn()
            render()
        end)
    end)
end

bind(Key.F7, function() setOpen(not open) end, false)
bind(Key.ESCAPE, function() setOpen(false) end, true)
bind(Key.Q, function() openTab(tab - 1) end, true)
bind(Key.E, function() openTab(tab + 1) end, true)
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

-- Mouse: hover selects, click runs. Cheap when closed (returns at once).
LoopAsync(30, function()
    if not open then return false end
    U.game(function()
        if not open then return end
        local m = UI.poll()
        local changed = false
        if m.clickTab then openTab(m.clickTab); changed = true end
        local top, page = current()
        if top and not m.clickTab then
            if m.hoverRow then
                local idx = view.first + m.hoverRow - 1
                if selectable(page.items[idx]) then top.sel = idx; changed = true end
            end
            if m.clickRow then
                local idx = view.first + m.clickRow - 1
                if selectable(page.items[idx]) then top.sel = idx; activateItem(page.items[idx]); changed = true end
            end
        end
        if changed then render() end
    end)
    return false
end)

-- Toggles (god mode, freeze, etc.) re-apply several times a second.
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
        G.frozenAt = {}
        open = false
        stack = {}
    end)
end)

U.log("Host Tools %s loaded. Press F7 in game.", VERSION)
