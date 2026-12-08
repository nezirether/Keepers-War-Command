-- Fixed-pool scrolling list: wheel and thumb, rows built once and re-filled.
local _, ns = ...
local List = {}
ns.List = List

-- opts: rowH, gap, build(row, index), fill(row, item, index), empty(frame) optional
function List.New(skin, parent, Kit, opts)
    local l = CreateFrame("Frame", nil, parent)
    l.rowH, l.gap, l.items, l.offset, l.pool = opts.rowH, opts.gap or 2, {}, 0, {}
    l.track = Kit.Fill(skin, l, "BACKGROUND", "row", 0.6)
    l.track:SetPoint("TOPRIGHT", l, "TOPRIGHT", 0, 0); l.track:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", 0, 0); l.track:SetWidth(4)
    l.thumb = Kit.Fill(skin, l, "OVERLAY", "trim")
    l.thumb:SetWidth(4)
    l:EnableMouseWheel(true)

    function l:Capacity()
        local h = self.viewH or self:GetHeight() or 0
        return math.max(1, math.floor((h + self.gap) / (self.rowH + self.gap)))
    end
    function l:SetViewHeight(h) self.viewH = h; self:SetHeight(h) end
    function l:SetItems(items) self.items = items or {}; self:Update() end
    function l:Scroll(delta)
        local max = math.max(0, #self.items - self:Capacity())
        self.offset = math.min(max, math.max(0, self.offset + delta))
        self:Update()
    end
    l:SetScript("OnMouseWheel", function(self, d) self:Scroll(d > 0 and -1 or 1) end)

    function l:Update()
        local cap = self:Capacity()
        local max = math.max(0, #self.items - cap)
        if self.offset > max then self.offset = max end
        local rowW = self:GetWidth() - 10
        for i = 1, cap do
            local row = self.pool[i]
            if not row then
                row = CreateFrame("Button", nil, self)
                row:SetHeight(self.rowH)
                opts.build(row, i)
                self.pool[i] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(i - 1) * (self.rowH + self.gap))
            row:SetWidth(math.max(1, rowW))
            local item = self.items[self.offset + i]
            row.item = item
            if item then opts.fill(row, item, self.offset + i); row:Show() else row:Hide() end
        end
        for i = cap + 1, #self.pool do self.pool[i]:Hide(); self.pool[i].item = nil end
        local show = #self.items > cap
        self.track:SetShown(show); self.thumb:SetShown(show)
        if show then
            local h = self.viewH or self:GetHeight()
            local th = math.max(18, h * cap / #self.items)
            local y = (h - th) * (max > 0 and self.offset / max or 0)
            self.thumb:ClearAllPoints()
            self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -y); self.thumb:SetHeight(th)
        end
        if self.onUpdate then self.onUpdate(self, #self.items) end
    end
    return l
end
