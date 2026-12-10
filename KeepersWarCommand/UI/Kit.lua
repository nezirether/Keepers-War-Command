-- KWC clean-slate UI kit. New code: flat matte surfaces, two faction palettes,
-- no imported art. Presentation only: nothing here reads or writes saved data.
local _, ns = ...
local Kit = {}
ns.Kit = Kit

Kit.palettes = {
    Horde = {
        name = "Horde", frame = { 0.16, 0.13, 0.12 }, trim = { 0.59, 0.38, 0.27 },
        inset = { 0.31, 0.10, 0.11 }, surface = { 0.06, 0.05, 0.05 }, row = { 0.09, 0.07, 0.07 },
        rowAlt = { 0.105, 0.085, 0.08 }, rail = { 0.125, 0.10, 0.09 }, text = { 0.91, 0.86, 0.80 },
        muted = { 0.66, 0.59, 0.54 }, accent = { 0.79, 0.51, 0.35 }, shadow = { 0.03, 0.02, 0.02 },
        hover = { 0.20, 0.14, 0.12 }, primary = { 0.50, 0.17, 0.15 }, primaryHover = { 0.62, 0.22, 0.19 },
    },
    Alliance = {
        name = "Alliance", frame = { 0.125, 0.17, 0.23 }, trim = { 0.65, 0.55, 0.33 },
        inset = { 0.15, 0.21, 0.36 }, surface = { 0.04, 0.055, 0.075 }, row = { 0.065, 0.085, 0.115 },
        rowAlt = { 0.08, 0.10, 0.135 }, rail = { 0.095, 0.13, 0.18 }, text = { 0.90, 0.91, 0.93 },
        muted = { 0.59, 0.64, 0.70 }, accent = { 0.78, 0.67, 0.42 }, shadow = { 0.02, 0.03, 0.04 },
        hover = { 0.12, 0.17, 0.25 }, primary = { 0.17, 0.30, 0.55 }, primaryHover = { 0.22, 0.38, 0.66 },
    },
}
Kit.tones = {
    danger = { 0.90, 0.30, 0.26 }, warn = { 0.93, 0.68, 0.25 }, good = { 0.45, 0.78, 0.42 },
    info = { 0.45, 0.68, 0.92 }, faint = { 0.50, 0.50, 0.50 },
}

function Kit.Faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    if f == "Alliance" then return Kit.palettes.Alliance, "Alliance" end
    return Kit.palettes.Horde, "Horde" -- unknown fails to a valid palette, never an error
end

local function paint(tex, c, a)
    if not c then return end
    if tex.SetColorTexture then tex:SetColorTexture(c[1], c[2], c[3], a or 1)
    else tex:SetTexture("Interface\\Buttons\\WHITE8X8"); tex:SetVertexColor(c[1], c[2], c[3], a or 1) end
end
Kit.Paint = paint

-- Palette registry: objects are recoloured when the faction palette is applied.
function Kit.NewSkin() return { items = {}, buttons = {} } end
function Kit.Register(skin, obj, kind, key, alpha)
    skin.items[#skin.items + 1] = { obj = obj, kind = kind, key = key, alpha = alpha }
    return obj
end
function Kit.Apply(skin, pal)
    for _, it in ipairs(skin.items) do
        local c = pal[it.key] or Kit.tones[it.key]
        if c then
            if it.kind == "tex" then paint(it.obj, c, it.alpha) else it.obj:SetTextColor(c[1], c[2], c[3], 1) end
        end
    end
    for _, b in ipairs(skin.buttons) do b.pal = pal; b:Refresh() end
end

function Kit.Fill(skin, parent, layer, key, alpha)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    return Kit.Register(skin, t, "tex", key, alpha)
end

function Kit.Text(skin, parent, size, key, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
    fs:SetJustifyH(justify or "LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return Kit.Register(skin, fs, "fs", key or "text")
end

-- Four 1-2px bars forming a border.
function Kit.Edge(skin, frame, key, px)
    px = px or 1
    local function bar(a, b, w, h)
        local t = Kit.Fill(skin, frame, "BORDER", key)
        t:SetPoint(a); t:SetPoint(b)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
    end
    bar("TOPLEFT", "TOPRIGHT", nil, px); bar("BOTTOMLEFT", "BOTTOMRIGHT", nil, px)
    bar("TOPLEFT", "BOTTOMLEFT", px, nil); bar("TOPRIGHT", "BOTTOMRIGHT", px, nil)
end

-- Compact age text from seconds: now, 42s, 5m, 2h, 3d.
function Kit.Age(seconds)
    if type(seconds) ~= "number" or seconds ~= seconds or seconds < 0 then return "" end
    if seconds < 5 then return "now" end
    if seconds < 60 then return math.floor(seconds) .. "s" end
    if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
    if seconds < 86400 then return math.floor(seconds / 3600) .. "h" end
    return math.floor(seconds / 86400) .. "d"
end

-- Ellipsize on UTF-8 character boundaries by measured width.
function Kit.Fit(fs, text, width)
    text = tostring(text or "")
    fs:SetText(text)
    if width <= 0 or fs:GetStringWidth() <= width then return text end
    local chars = {}
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    local lo, hi, best = 0, #chars, 0
    while lo <= hi do
        local mid = math.floor((lo + hi) / 2)
        fs:SetText(table.concat(chars, "", 1, mid) .. "...")
        if fs:GetStringWidth() <= width then best = mid; lo = mid + 1 else hi = mid - 1 end
    end
    local out = table.concat(chars, "", 1, best) .. "..."
    fs:SetText(out)
    return out
end

function Kit.Tip(frame, lines)
    frame:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local l = type(lines) == "function" and lines(self) or lines
        if not l or #l == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(l[1], 1, 1, 1, 1, true)
        for i = 2, #l do GameTooltip:AddLine(l[i], 0.85, 0.82, 0.76, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- Button: style "primary" | "secondary". Disabled buttons stay readable and say why via tooltip.
function Kit.Button(skin, parent, label, w, h, onClick, style)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.style = style or "secondary"
    b.bg = Kit.Fill(skin, b, "BACKGROUND", b.style == "primary" and "primary" or "row")
    b.bg:SetAllPoints(b)
    Kit.Edge(skin, b, b.style == "primary" and "accent" or "trim", 1)
    b.label = Kit.Text(skin, b, 13, "text", "CENTER")
    b.label:SetAllPoints(b); b.label:SetText(label)
    b.enabled = true
    skin.buttons[#skin.buttons + 1] = b
    b:SetScript("OnClick", function(self)
        if self.enabled and onClick then onClick(self) end
    end)
    b:SetScript("OnEnter", function(self) self.hot = true; self:Refresh() end)
    b:SetScript("OnLeave", function(self) self.hot = false; self:Refresh() end)
    function b:Refresh()
        local pal = self.pal
        if not pal then return end
        local key = self.style == "primary" and (self.hot and "primaryHover" or "primary") or (self.hot and "hover" or "row")
        if self.selected then key = "inset" end
        paint(self.bg, pal[key], 1)
        self.label:SetAlpha(self.enabled and 1 or 0.45)
        if self.mark then self.mark:SetShown(self.selected == true) end
    end
    function b:SetSelected(on) self.selected = on and true or false; self:Refresh() end
    function b:SetLabel(t) self.label:SetText(t) end
    function b:SetEnabledState(on, why)
        self.enabled = on and true or false
        self.why = why
        self:Refresh()
    end
    b:SetScript("OnShow", function(self) self:Refresh() end)
    return b
end

-- Single-line text input. onEnter(text) fires on Enter; Escape clears focus only.
function Kit.Input(skin, parent, w, h, hint, onEnter, maxLetters)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(w, h)
    e.bg = Kit.Fill(skin, e, "BACKGROUND", "surface"); e.bg:SetAllPoints(e)
    Kit.Edge(skin, e, "trim", 1)
    e:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    e:SetAutoFocus(false); e:SetMaxLetters(maxLetters or 40)
    e:SetTextInsets(8, 8, 0, 0)
    e.hint = Kit.Text(skin, e, 12, "muted"); e.hint:SetPoint("LEFT", e, "LEFT", 8, 0); e.hint:SetText(hint or "")
    local function sync(self) self.hint:SetShown((self:GetText() or "") == "" and not self.focused) end
    e:SetScript("OnEditFocusGained", function(self) self.focused = true; sync(self) end)
    e:SetScript("OnEditFocusLost", function(self) self.focused = false; sync(self) end)
    e:SetScript("OnTextChanged", function(self, user) sync(self); if user and self.onChange then self.onChange(self:GetText()) end end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if onEnter then onEnter(self:GetText()) end end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    function e:Reset() self:SetText(""); self.focused = false; sync(self) end
    return e
end

-- Whole-copper amount as "12g 5s 3c" (largest units only); nil for non-numbers.
function Kit.Money(copper)
    if type(copper) ~= "number" then return nil end
    copper = math.floor(copper)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. "g" end
    if s > 0 then t[#t + 1] = s .. "s" end
    if c > 0 or #t == 0 then t[#t + 1] = c .. "c" end
    return table.concat(t, " ")
end
