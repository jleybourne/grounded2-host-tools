-- In-game overlay built from plain UMG widgets at runtime (no .pak needed).
local U = require("util")

local UI = { LINES = 22 }

local widget, lines = nil, {}

local function cls(path) return StaticFindObject(path) end

local function new(path, outer, name)
    return StaticConstructObject(cls(path), outer, FName(name))
end

local COLORS = {
    title  = { R = 0.55, G = 0.95, B = 0.45, A = 1 },
    text   = { R = 0.92, G = 0.92, B = 0.92, A = 1 },
    sel    = { R = 1.00, G = 0.82, B = 0.25, A = 1 },
    dim    = { R = 0.55, G = 0.55, B = 0.55, A = 1 },
    status = { R = 0.45, G = 0.80, B = 1.00, A = 1 },
}

function UI.valid() return U.valid(widget) end

function UI.build()
    if U.valid(widget) then return true end
    lines = {}
    local gi = FindFirstOf("GameInstance")
    if not U.valid(gi) then return false end
    widget = new("/Script/UMG.UserWidget", gi, "HostToolsMenu")
    local tree = new("/Script/UMG.WidgetTree", widget, "HostToolsTree")
    widget.WidgetTree = tree
    local canvas = new("/Script/UMG.CanvasPanel", tree, "HostToolsCanvas")
    tree.RootWidget = canvas

    local border = new("/Script/UMG.Border", tree, "HostToolsBorder")
    border:SetBrushColor({ R = 0.02, G = 0.03, B = 0.02, A = 0.88 })
    border:SetPadding({ Left = 18, Top = 12, Right = 18, Bottom = 12 })
    local slot = canvas:AddChildToCanvas(border)
    slot:SetAutoSize(true)
    slot:SetPosition({ X = 48.0, Y = 110.0 })

    local vbox = new("/Script/UMG.VerticalBox", tree, "HostToolsVBox")
    border:SetContent(vbox)

    for i = 1, UI.LINES do
        local tb = new("/Script/UMG.TextBlock", tree, "HostToolsLine" .. i)
        pcall(function() tb.Font.Size = (i == 1) and 20 or 15 end)
        tb:SetText(FText(" "))
        vbox:AddChildToVerticalBox(tb)
        lines[i] = tb
    end

    widget:AddToViewport(10000)
    widget:SetVisibility(1) -- Collapsed until opened
    U.log("menu widget built")
    return true
end

function UI.show(on)
    if not U.valid(widget) and not UI.build() then return end
    widget:SetVisibility(on and 3 or 1) -- 3 = HitTestInvisible, 1 = Collapsed
end

-- rows: array of { text = string, style = "title"|"text"|"sel"|"dim"|"status" }
function UI.render(rows)
    if not U.valid(widget) then return end
    for i = 1, UI.LINES do
        local tb = lines[i]
        local r = rows[i]
        if U.valid(tb) then
            tb:SetText(FText(r and r.text or " "))
            tb:SetColorAndOpacity({ SpecifiedColor = COLORS[r and r.style or "text"] or COLORS.text, ColorUseRule = 0 })
        end
    end
end

function UI.destroy()
    if U.valid(widget) then pcall(function() widget:RemoveFromParent() end) end
    widget = nil
    lines = {}
end

return UI
