-- In-game overlay built from plain UMG widgets at runtime (no .pak needed).
--
-- Layout:
--   [ header bar: title + breadcrumb ]
--   [ rows: label ..................... value ]   (selected row highlighted)
--   [ status / footer hints ]
local U = require("util")

local UI = { ROWS = 16, WIDTH = 560.0 }

local widget, root, header, title, crumb, status, footer
local rows = {} -- { border, label, value }

local C = {
    panel     = { R = 0.018, G = 0.022, B = 0.026, A = 0.94 },
    header    = { R = 0.10,  G = 0.30,  B = 0.07,  A = 1.0 },
    rowBg     = { R = 0.0,   G = 0.0,   B = 0.0,   A = 0.0 },
    rowSel    = { R = 0.55,  G = 0.40,  B = 0.04,  A = 0.55 },
    footerBg  = { R = 0.0,   G = 0.0,   B = 0.0,   A = 0.35 },
    white     = { R = 1.0,   G = 1.0,   B = 1.0,   A = 1.0 },
    text      = { R = 0.86,  G = 0.86,  B = 0.84,  A = 1.0 },
    selText   = { R = 1.0,   G = 0.86,  B = 0.35,  A = 1.0 },
    dim       = { R = 0.36,  G = 0.36,  B = 0.36,  A = 1.0 },
    crumb     = { R = 0.70,  G = 0.88,  B = 0.62,  A = 1.0 },
    on        = { R = 0.35,  G = 0.95,  B = 0.30,  A = 1.0 },
    off       = { R = 0.55,  G = 0.55,  B = 0.55,  A = 1.0 },
    value     = { R = 0.55,  G = 0.80,  B = 1.0,   A = 1.0 },
    good      = { R = 0.45,  G = 0.95,  B = 0.45,  A = 1.0 },
    bad       = { R = 1.0,   G = 0.40,  B = 0.35,  A = 1.0 },
    hint      = { R = 0.50,  G = 0.52,  B = 0.55,  A = 1.0 },
}
UI.C = C

local function new(path, outer, name)
    return StaticConstructObject(StaticFindObject(path), outer, FName(name))
end

local function slate(c) return { SpecifiedColor = c, ColorUseRule = 0 } end

local function text(tree, name, size, bold)
    local tb = new("/Script/UMG.TextBlock", tree, name)
    pcall(function()
        tb.Font.Size = size
        if bold then tb.Font.TypefaceFontName = FName("Bold") end
    end)
    pcall(function() tb:SetShadowOffset({ X = 1.0, Y = 1.0 }) end)
    tb:SetText(FText(" "))
    return tb
end

local function setText(tb, s, color)
    if not U.valid(tb) then return end
    tb:SetText(FText(s ~= "" and s or " "))
    if color then tb:SetColorAndOpacity(slate(color)) end
end

function UI.valid() return U.valid(widget) end
function UI.widget() return widget end

function UI.build()
    if U.valid(widget) then return true end
    rows = {}
    local gi = FindFirstOf("GameInstance")
    if not U.valid(gi) then return false end

    widget = new("/Script/UMG.UserWidget", gi, "HostToolsMenu")
    pcall(function() widget.bIsFocusable = true end)
    local tree = new("/Script/UMG.WidgetTree", widget, "HostToolsTree")
    widget.WidgetTree = tree

    local canvas = new("/Script/UMG.CanvasPanel", tree, "HTCanvas")
    tree.RootWidget = canvas

    -- Fixed-width panel.
    local size = new("/Script/UMG.SizeBox", tree, "HTSize")
    size:SetWidthOverride(UI.WIDTH)
    local cslot = canvas:AddChildToCanvas(size)
    cslot:SetAutoSize(true)
    cslot:SetPosition({ X = 56.0, Y = 120.0 })

    root = new("/Script/UMG.Border", tree, "HTPanel")
    root:SetBrushColor(C.panel)
    root:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 0 })
    size:SetContent(root)

    local vbox = new("/Script/UMG.VerticalBox", tree, "HTVBox")
    root:SetContent(vbox)

    -- Header bar.
    header = new("/Script/UMG.Border", tree, "HTHeader")
    header:SetBrushColor(C.header)
    header:SetPadding({ Left = 18, Top = 12, Right = 18, Bottom = 10 })
    vbox:AddChildToVerticalBox(header)
    local hbox = new("/Script/UMG.VerticalBox", tree, "HTHeaderBox")
    header:SetContent(hbox)
    title = text(tree, "HTTitle", 22, true)
    setText(title, "GROUNDED 2  HOST TOOLS", C.white)
    hbox:AddChildToVerticalBox(title)
    crumb = text(tree, "HTCrumb", 13, false)
    hbox:AddChildToVerticalBox(crumb)

    -- Spacer.
    local pad = new("/Script/UMG.Border", tree, "HTTopPad")
    pad:SetBrushColor(C.rowBg)
    pad:SetPadding({ Left = 0, Top = 4, Right = 0, Bottom = 0 })
    vbox:AddChildToVerticalBox(pad)

    -- Rows.
    for i = 1, UI.ROWS do
        local b = new("/Script/UMG.Border", tree, "HTRow" .. i)
        b:SetBrushColor(C.rowBg)
        b:SetPadding({ Left = 18, Top = 5, Right = 18, Bottom = 5 })
        vbox:AddChildToVerticalBox(b)
        local h = new("/Script/UMG.HorizontalBox", tree, "HTRowBox" .. i)
        b:SetContent(h)
        local l = text(tree, "HTRowLabel" .. i, 16, false)
        local ls = h:AddChildToHorizontalBox(l)
        pcall(function() ls:SetSize({ SizeRule = 1, Value = 1.0 }) end) -- Fill
        local v = text(tree, "HTRowValue" .. i, 16, true)
        local vs = h:AddChildToHorizontalBox(v)
        pcall(function() vs:SetPadding({ Left = 16, Top = 0, Right = 0, Bottom = 0 }) end)
        rows[i] = { border = b, label = l, value = v }
    end

    -- Status + footer.
    local fb = new("/Script/UMG.Border", tree, "HTFooter")
    fb:SetBrushColor(C.footerBg)
    fb:SetPadding({ Left = 18, Top = 8, Right = 18, Bottom = 10 })
    vbox:AddChildToVerticalBox(fb)
    local fbox = new("/Script/UMG.VerticalBox", tree, "HTFooterBox")
    fb:SetContent(fbox)
    status = text(tree, "HTStatus", 14, true)
    fbox:AddChildToVerticalBox(status)
    footer = text(tree, "HTHints", 12, false)
    setText(footer, "F7 / Esc close    Up/Down select    Left/Right change    Enter run    Backspace back", C.hint)
    fbox:AddChildToVerticalBox(footer)

    widget:AddToViewport(10000)
    widget:SetVisibility(1) -- Collapsed until opened
    U.log("menu widget built")
    return true
end

-- Input capture: while open the menu owns keyboard focus, so the game
-- (movement, hotbar, its own menus) sees none of the keys.
local function blockInput(pc, on)
    if not U.valid(pc) then return end
    local lib = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    if on then
        pcall(function() lib:SetInputMode_UIOnlyEx(pc, widget, 0, true) end)
        pcall(function() widget:SetKeyboardFocus() end)
        pcall(function() pc.bShowMouseCursor = false end)
    else
        pcall(function() lib:SetInputMode_GameOnly(pc, true) end)
        pcall(function() lib:SetFocusToGameViewport() end)
    end
    pcall(function() pc:SetIgnoreMoveInput(on) end)
    pcall(function() pc:SetIgnoreLookInput(on) end)
    if not on then pcall(function() pc:ResetIgnoreInputFlags() end) end
end

function UI.show(on, pc)
    if not U.valid(widget) and not UI.build() then return end
    widget:SetVisibility(on and 0 or 1) -- 0 = Visible (eats mouse), 1 = Collapsed
    blockInput(pc, on)
end

-- Keep focus on the menu (the game can steal it, e.g. when a popup appears).
function UI.keepFocus(pc)
    if not U.valid(widget) then return end
    local ok, has = pcall(function() return widget:HasKeyboardFocus() end)
    if ok and has then return end
    blockInput(pc, true)
end

-- model = { crumb, rows = { { label, value, valueColor, selected, disabled } }, status, statusColor }
function UI.render(m)
    if not U.valid(widget) then return end
    setText(crumb, m.crumb or "", C.crumb)
    for i = 1, UI.ROWS do
        local r, row = rows[i], m.rows[i]
        if r then
            if row then
                r.border:SetBrushColor(row.selected and C.rowSel or C.rowBg)
                local lc = row.disabled and C.dim or (row.selected and C.selText or C.text)
                setText(r.label, row.label or "", lc)
                setText(r.value, row.value or "", row.disabled and C.dim or (row.valueColor or C.value))
            else
                r.border:SetBrushColor(C.rowBg)
                setText(r.label, "", C.text)
                setText(r.value, "", C.text)
            end
        end
    end
    setText(status, m.status or "", m.statusColor or C.hint)
end

function UI.destroy()
    if U.valid(widget) then pcall(function() widget:RemoveFromParent() end) end
    widget = nil
    rows = {}
end

return UI
