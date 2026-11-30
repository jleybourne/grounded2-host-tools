-- In-game overlay built from plain UMG widgets at runtime (no .pak needed).
-- Visual style matches the PEAK / R.E.P.O. host menus: charcoal window, rounded
-- corners, orange accent, tab bar, uppercase section headings, switch toggles.
local U = require("util")

local UI = { ROWS = 14, TABS = 6, WIDTH = 600.0 }

-- sRGB hex -> linear colour (UMG colours are linear; the PEAK palette is sRGB).
local function hex(h, a)
    local function ch(i)
        local v = tonumber(h:sub(i, i + 1), 16) / 255
        return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    return { R = ch(1), G = ch(3), B = ch(5), A = a or 1.0 }
end

local C = {
    window    = hex("14171C", 0.96),
    card      = hex("262C36"),
    cardSel   = hex("343C49"),
    control   = hex("363E4B"),
    track     = hex("4A5361"),
    accent    = hex("F5A524"),
    good      = hex("3DDC97"),
    bad       = hex("F05D5E"),
    text      = hex("E8EAED"),
    muted     = hex("A3AAB4"),
    dim       = hex("5C636E"),
    onAccent  = hex("14171C"),
    white     = hex("FFFFFF"),
    none      = { R = 0, G = 0, B = 0, A = 0 },
}
UI.C = C

local function tint(c, a) return { R = c.R, G = c.G, B = c.B, A = a } end

local widget, tree
local title, pill, pillText, status, hints, moreUp, moreDown
local tabs, rows = {}, {}

------------------------------------------------------------------------
-- Widget helpers
------------------------------------------------------------------------

local function new(path, name)
    return StaticConstructObject(StaticFindObject(path), tree, FName(name))
end

local function slate(c) return { SpecifiedColor = c, ColorUseRule = 0 } end

-- Rounded-corner brush. Falls back to a square box if the struct write fails.
local function round(border, r)
    pcall(function()
        local b = border.Background
        b.DrawAs = 4 -- ESlateBrushDrawType::RoundedBox
        b.OutlineSettings.RoundingType = 0 -- FixedRadius
        b.OutlineSettings.CornerRadii = { X = r, Y = r, Z = r, W = r }
    end)
end

local function box(name, color, radius, l, t, r, b)
    local bd = new("/Script/UMG.Border", name)
    round(bd, radius or 0)
    bd:SetBrushColor(color)
    bd:SetPadding({ Left = l or 0, Top = t or 0, Right = r or l or 0, Bottom = b or t or 0 })
    return bd
end

local function text(name, size, bold, color)
    local tb = new("/Script/UMG.TextBlock", name)
    pcall(function()
        tb.Font.Size = size
        tb.Font.TypefaceFontName = FName(bold and "Bold" or "Regular")
    end)
    tb:SetText(FText(" "))
    if color then tb:SetColorAndOpacity(slate(color)) end
    return tb
end

local function setText(tb, s, color)
    if not U.valid(tb) then return end
    tb:SetText(FText((s and s ~= "") and s or " "))
    if color then tb:SetColorAndOpacity(slate(color)) end
end

local function sized(name, w, h, child)
    local s = new("/Script/UMG.SizeBox", name)
    if w then s:SetWidthOverride(w) end
    if h then s:SetHeightOverride(h) end
    if child then s:SetContent(child) end
    return s
end

-- Invisible button used only for mouse hover/click polling.
local function hitButton(name, child)
    local btn = new("/Script/UMG.Button", name)
    pcall(function() btn:SetBackgroundColor(C.none) end)
    pcall(function() btn.IsFocusable = false end)
    pcall(function() btn:SetFocusable(false) end)
    btn:SetContent(child)
    return btn
end

local function vslot(slot, top)
    pcall(function() slot:SetPadding({ Left = 0, Top = top or 0, Right = 0, Bottom = 0 }) end)
end

local function hfill(slot)
    pcall(function() slot:SetSize({ SizeRule = 1, Value = 1.0 }) end)
    pcall(function() slot:SetVerticalAlignment(2) end)
end

local function hauto(slot, left)
    pcall(function() slot:SetVerticalAlignment(2) end)
    if left then pcall(function() slot:SetPadding({ Left = left, Top = 0, Right = 0, Bottom = 0 }) end) end
end

local function vis(w, on) if U.valid(w) then w:SetVisibility(on and 3 or 1) end end -- 3 HitTestInvisible, 1 Collapsed

------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------

function UI.valid() return U.valid(widget) end

function UI.build()
    if U.valid(widget) then return true end
    tabs, rows = {}, {}
    local gi = FindFirstOf("GameInstance")
    if not U.valid(gi) then return false end

    widget = StaticConstructObject(StaticFindObject("/Script/UMG.UserWidget"), gi, FName("HostToolsMenu"))
    pcall(function() widget.bIsFocusable = true end)
    tree = StaticConstructObject(StaticFindObject("/Script/UMG.WidgetTree"), widget, FName("HostToolsTree"))
    widget.WidgetTree = tree

    local canvas = new("/Script/UMG.CanvasPanel", "HTCanvas")
    tree.RootWidget = canvas

    local win = box("HTWindow", C.window, 12, 16, 14)
    local frame = sized("HTFrame", UI.WIDTH, nil, win)
    local cs = canvas:AddChildToCanvas(frame)
    cs:SetAutoSize(true)
    cs:SetPosition({ X = 60.0, Y = 100.0 })

    local col = new("/Script/UMG.VerticalBox", "HTCol")
    win:SetContent(col)

    -- Header: title + HOST pill.
    local head = new("/Script/UMG.HorizontalBox", "HTHead")
    vslot(col:AddChildToVerticalBox(head), 0)
    title = text("HTTitle", 18, true, C.text)
    setText(title, "Grounded 2 Host Menu")
    hfill(head:AddChildToHorizontalBox(title))
    pill = box("HTPill", tint(C.good, 0.22), 10, 10, 3)
    pillText = text("HTPillText", 11, true, C.good)
    pill:SetContent(pillText)
    hauto(head:AddChildToHorizontalBox(pill))

    -- Tab bar.
    local tabRow = new("/Script/UMG.HorizontalBox", "HTTabs")
    vslot(col:AddChildToVerticalBox(tabRow), 12)
    for i = 1, UI.TABS do
        local bg = box("HTTabBg" .. i, C.control, 7, 6, 6)
        pcall(function() bg:SetHorizontalAlignment(2) end)
        local t = text("HTTabText" .. i, 13, false, C.text)
        bg:SetContent(t)
        local btn = hitButton("HTTabBtn" .. i, bg)
        local slot = tabRow:AddChildToHorizontalBox(btn)
        hfill(slot)
        if i > 1 then pcall(function() slot:SetPadding({ Left = 6, Top = 0, Right = 0, Bottom = 0 }) end) end
        tabs[i] = { btn = btn, bg = bg, text = t, pressed = false, hovered = false }
    end

    moreUp = text("HTMoreUp", 11, false, C.muted)
    vslot(col:AddChildToVerticalBox(moreUp), 8)

    -- Rows. Each can render as a section heading or as a rounded tile.
    for i = 1, UI.ROWS do
        local tile = box("HTRow" .. i, C.card, 7, 12, 7)
        local h = new("/Script/UMG.HorizontalBox", "HTRowH" .. i)
        tile:SetContent(h)

        -- Accent bar on the selected row.
        local bar = box("HTRowBar" .. i, C.accent, 2)
        local barBox = sized("HTRowBarS" .. i, 3, 18, bar)
        hauto(h:AddChildToHorizontalBox(barBox))

        -- Switch: track + knob.
        local knob = box("HTKnob" .. i, C.white, 7)
        local knobBox = sized("HTKnobS" .. i, 14, 14, knob)
        local track = box("HTTrack" .. i, C.track, 9, 2, 2)
        track:SetContent(knobBox)
        local trackBox = sized("HTTrackS" .. i, 36, 18, track)
        hauto(h:AddChildToHorizontalBox(trackBox), 8)

        local label = text("HTLabel" .. i, 14, false, C.text)
        local ls = h:AddChildToHorizontalBox(label)
        hfill(ls)
        pcall(function() ls:SetPadding({ Left = 10, Top = 0, Right = 0, Bottom = 0 }) end)

        local val = box("HTVal" .. i, C.none, 6, 8, 2)
        local valText = text("HTValText" .. i, 13, true, C.accent)
        val:SetContent(valText)
        hauto(h:AddChildToHorizontalBox(val), 8)

        local btn = hitButton("HTRowBtn" .. i, tile)
        vslot(col:AddChildToVerticalBox(btn), 4)
        rows[i] = { btn = btn, tile = tile, bar = barBox, track = track, trackBox = trackBox,
            label = label, val = val, valText = valText, ls = ls, pressed = false, hovered = false }
    end

    moreDown = text("HTMoreDown", 11, false, C.muted)
    vslot(col:AddChildToVerticalBox(moreDown), 4)

    -- Footer.
    status = text("HTStatus", 13, true, C.muted)
    vslot(col:AddChildToVerticalBox(status), 8)
    hints = text("HTHints", 11, false, C.dim)
    setText(hints, "F7 close    Q / E tabs    Up / Down select    Left / Right change    Enter run    Backspace back")
    vslot(col:AddChildToVerticalBox(hints), 4)

    widget:AddToViewport(10000)
    widget:SetVisibility(1)
    U.log("menu widget built")
    return true
end

------------------------------------------------------------------------
-- Input capture
------------------------------------------------------------------------

local function blockInput(pc, on)
    if not U.valid(pc) then return end
    local lib = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    if on then
        pcall(function() lib:SetInputMode_UIOnlyEx(pc, widget, 0, true) end)
        pcall(function() widget:SetKeyboardFocus() end)
        pcall(function() pc.bShowMouseCursor = true end)
    else
        pcall(function() lib:SetInputMode_GameOnly(pc, true) end)
        pcall(function() lib:SetFocusToGameViewport() end)
        pcall(function() pc.bShowMouseCursor = false end)
    end
    pcall(function() pc:SetIgnoreMoveInput(on) end)
    pcall(function() pc:SetIgnoreLookInput(on) end)
    if not on then pcall(function() pc:ResetIgnoreInputFlags() end) end
end

function UI.show(on, pc)
    if not U.valid(widget) and not UI.build() then return end
    widget:SetVisibility(on and 4 or 1) -- 4 SelfHitTestInvisible (children clickable), 1 Collapsed
    blockInput(pc, on)
end

function UI.keepFocus(pc)
    if not U.valid(widget) then return end
    local ok, has = pcall(function() return widget:HasKeyboardFocus() or widget:HasFocusedDescendants() end)
    if ok and has then return end
    blockInput(pc, true)
end

------------------------------------------------------------------------
-- Mouse polling: returns { hoverRow, clickRow, clickTab }
------------------------------------------------------------------------

local function edge(e)
    local okH, hov = pcall(function() return e.btn:IsHovered() end)
    local okP, prs = pcall(function() return e.btn:IsPressed() end)
    hov, prs = okH and hov or false, okP and prs or false
    local entered = hov and not e.hovered
    local clicked = e.pressed and not prs and hov
    e.hovered, e.pressed = hov, prs
    return entered, clicked
end

function UI.poll()
    local out = {}
    if not U.valid(widget) then return out end
    for i, t in ipairs(tabs) do
        local _, clicked = edge(t)
        if clicked then out.clickTab = i end
    end
    for i, r in ipairs(rows) do
        local entered, clicked = edge(r)
        if entered then out.hoverRow = i end
        if clicked then out.clickRow = i end
    end
    return out
end

------------------------------------------------------------------------
-- Render
-- model = {
--   role = "HOST"|"GUEST"|"OFFLINE", tabs = { names }, tab = index,
--   rows = { { heading=bool, kind, label, value, on, selected, disabled, danger } },
--   above = n, below = n, status = string, statusColor = color }
------------------------------------------------------------------------

function UI.render(m)
    if not U.valid(widget) then return end

    local roleColor = m.role == "HOST" and C.good or (m.role == "GUEST" and C.accent or C.muted)
    pill:SetBrushColor(tint(roleColor, 0.22))
    setText(pillText, m.role or "", roleColor)

    for i, t in ipairs(tabs) do
        local name = m.tabs[i]
        if name then
            vis(t.btn, true)
            local sel = i == m.tab
            t.bg:SetBrushColor(sel and C.accent or (t.hovered and C.cardSel or C.control))
            setText(t.text, name, sel and C.onAccent or C.text)
            pcall(function() t.text.Font.TypefaceFontName = FName(sel and "Bold" or "Regular") end)
        else
            vis(t.btn, false)
        end
    end

    setText(moreUp, (m.above or 0) > 0 and string.format("%d more above", m.above) or "", C.muted)
    setText(moreDown, (m.below or 0) > 0 and string.format("%d more below", m.below) or "", C.muted)

    for i, r in ipairs(rows) do
        local row = m.rows[i]
        if not row then
            vis(r.btn, false)
        elseif row.heading then
            vis(r.btn, true)
            r.tile:SetBrushColor(C.none)
            r.tile:SetPadding({ Left = 2, Top = 10, Right = 2, Bottom = 0 })
            vis(r.bar, false); vis(r.trackBox, false); vis(r.val, false)
            pcall(function() r.ls:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 0 }) end)
            setText(r.label, string.upper(row.label or ""), C.accent)
            pcall(function() r.label.Font.Size = 12; r.label.Font.TypefaceFontName = FName("Bold") end)
        else
            vis(r.btn, true)
            local sel = row.selected
            r.tile:SetBrushColor(sel and C.cardSel or C.card)
            r.tile:SetPadding({ Left = 10, Top = 7, Right = 12, Bottom = 7 })
            vis(r.bar, sel)
            pcall(function() r.label.Font.Size = 14; r.label.Font.TypefaceFontName = FName(sel and "Bold" or "Regular") end)

            local lc = row.disabled and C.dim or (row.danger and C.bad or C.text)
            setText(r.label, row.label or "", lc)
            pcall(function() r.ls:SetPadding({ Left = row.kind == "toggle" and 10 or (sel and 9 or 12), Top = 0, Right = 0, Bottom = 0 }) end)

            -- Switch for toggles.
            if row.kind == "toggle" then
                vis(r.trackBox, true)
                r.track:SetBrushColor(row.on and C.accent or C.track)
                pcall(function() r.track:SetHorizontalAlignment(row.on and 3 or 1) end)
            else
                vis(r.trackBox, false)
            end

            -- Right-hand value / pill.
            local v, vc, vb = row.value, C.accent, C.none
            if row.kind == "action" and sel and not row.disabled then
                v, vc, vb = "RUN", row.danger and C.bad or C.accent, tint(row.danger and C.bad or C.accent, 0.18)
            elseif row.kind == "page" then
                v, vc = ">", C.muted
            elseif row.kind == "number" then
                vb = tint(C.accent, 0.14)
            elseif row.kind == "info" then
                v = nil
            end
            if row.disabled then vc, vb = C.dim, C.none end
            if v and v ~= "" then
                vis(r.val, true)
                r.val:SetBrushColor(vb)
                setText(r.valText, v, vc)
            else
                vis(r.val, false)
            end
        end
    end

    setText(status, m.status or "", m.statusColor or C.muted)
end

function UI.destroy()
    if U.valid(widget) then pcall(function() widget:RemoveFromParent() end) end
    widget, tree = nil, nil
    tabs, rows = {}, {}
end

return UI
