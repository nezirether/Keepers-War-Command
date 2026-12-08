-- Minimal off-client WoW stub for presentation logic. It proves layout and data handling
-- only; it is not the game and nothing here counts as native verification.
local S = {}

function S.New(opts)
    opts = opts or {}
    local env = setmetatable({}, { __index = _G })
    local all = {}
    local Frame = {}
    Frame.__index = Frame
    local noop = function() end
    local function widget(kind, parent)
        local o = setmetatable({ kind = kind, parent = parent, shown = true, text = "", width = 0, height = 0,
            points = {}, scripts = {}, alpha = 1, children = {} }, Frame)
        if parent then parent.children[#parent.children + 1] = o end
        all[#all + 1] = o
        return o
    end
    function Frame:CreateTexture() return widget("Texture", self) end
    function Frame:CreateFontString() local t = widget("FontString", self); t.fontSize = 12; return t end
    function Frame:SetFont(f, s) self.fontSize = s end
    function Frame:SetText(t) self.text = t == nil and "" or tostring(t) end
    function Frame:GetText() return self.text end
    function Frame:GetStringWidth() return #self.text * (self.fontSize or 12) * 0.5 end
    function Frame:SetSize(w, h) self.width, self.height = w, h end
    function Frame:SetWidth(w) self.width = w end
    function Frame:SetHeight(h) self.height = h end
    function Frame:GetWidth() return self.width end
    function Frame:GetHeight() return self.height end
    function Frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function Frame:ClearAllPoints() self.points = {} end
    function Frame:SetAllPoints(p) self.allPoints = p or true end
    function Frame:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
    function Frame:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
    function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
    function Frame:IsShown() return self.shown end
    function Frame:SetScript(n, f) self.scripts[n] = f end
    function Frame:GetScript(n) return self.scripts[n] end
    function Frame:HookScript(n, f) self.scripts[n] = f end
    function Frame:SetAlpha(a) self.alpha = a end
    function Frame:SetTexture(t) self.texture = t end
    function Frame:SetAtlas(a) self.atlas = a; self.texture = nil end
    function Frame:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
    function Frame:SetTextColor(r, g, b) self.textColor = { r, g, b } end
    function Frame:SetFrameLevel(n) self.level = n end
    function Frame:GetFrameLevel() return self.level or 1 end
    function Frame:GetParent() return self.parent end
    function Frame:EnableMouse() end
    function Frame:EnableMouseWheel() end
    function Frame:EnableKeyboard() self.keyboard = true end
    function Frame:SetPropagateKeyboardInput(v) self.propagate = v end
    function Frame:RegisterEvent(e) self._events = self._events or {}; self._events[e] = true end
    function Frame:Click() if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
    setmetatable(Frame, { __index = function(_, k) if type(k) == "string" and k:match("^[A-Z]") then return noop end end })

    env.CreateFrame = function(kind, name, parent)
        local o = widget(kind, parent)
        o.name = name
        if name then env[name] = o end
        return o
    end
    env.UIParent = widget("Frame", nil)
    env.UIParent.width, env.UIParent.height = opts.vw or 1920, opts.vh or 1080
    env.UISpecialFrames = {}
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.UnitFactionGroup = function() return opts.faction or "Horde" end
    env.GameTooltip = setmetatable({ lines = {} }, { __index = function() return noop end })
    env.SlashCmdList = {}
    env.DEFAULT_CHAT_FRAME = { messages = {}, AddMessage = function(self, m) self.messages[#self.messages + 1] = m end }
    env.time = os.time
    env.CLASS_ICON_TCOORDS = nil
    env.C_Texture = { GetAtlasInfo = function(name) return opts.atlases and opts.atlases[name] or nil end }
    env.unpack = unpack
    env._G = env
    env.all = all
    return env
end

-- Loads the addon files from the TOC in order with a shared private namespace.
function S.Load(env)
    local ns = {}
    local files = {}
    for line in io.lines("KeepersWarCommand/KeepersWarCommand.toc") do
        if line:match("%.lua%s*$") then files[#files + 1] = line:gsub("%s+$", "") end
    end
    for _, f in ipairs(files) do
        local chunk, err = loadfile("KeepersWarCommand/" .. f)
        assert(chunk, err)
        setfenv(chunk, env)
        chunk("KeepersWarCommand", ns)
    end
    return ns, files
end

return S
