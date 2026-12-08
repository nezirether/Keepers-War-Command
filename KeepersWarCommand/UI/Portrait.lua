-- Native portrait: the client's own race atlas when it exists, else the class icon crop,
-- else a matte tile with an initial. Never invents a race or class.
local _, ns = ...
local Portrait = {}
ns.Portrait = Portrait

local CLASS_SHEET = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local function squash(v) return tostring(v or ""):lower():gsub("[%s%-_]", "") end

local RACE = { human = "human", dwarf = "dwarf", nightelf = "nightelf", gnome = "gnome", draenei = "draenei",
    orc = "orc", undead = "undead", scourge = "undead", tauren = "tauren", troll = "troll", bloodelf = "bloodelf" }
local CLASS = { warrior = "WARRIOR", paladin = "PALADIN", hunter = "HUNTER", rogue = "ROGUE", priest = "PRIEST",
    shaman = "SHAMAN", mage = "MAGE", warlock = "WARLOCK", druid = "DRUID" }
local FALLBACK_COORDS = { WARRIOR = { 0, .25, 0, .25 }, MAGE = { .25, .5, 0, .25 }, ROGUE = { .5, .75, 0, .25 },
    DRUID = { .75, 1, 0, .25 }, HUNTER = { 0, .25, .25, .5 }, SHAMAN = { .25, .5, .25, .5 }, PRIEST = { .5, .75, .25, .5 },
    WARLOCK = { .75, 1, .25, .5 }, PALADIN = { 0, .25, .5, .75 } }

local function atlasExists(name)
    if C_Texture and C_Texture.GetAtlasInfo then
        local ok, info = pcall(C_Texture.GetAtlasInfo, name)
        return ok and info ~= nil
    end
    return false
end

function Portrait.Resolve(race, class, sex)
    local r, c = RACE[squash(race)], CLASS[squash(class)]
    local out = { race = r, class = c }
    if r then
        local face = sex == 3 and "female" or "male" -- unknown sex uses the neutral default face
        local atlas = "raceicon128-" .. r .. "-" .. face
        if atlasExists(atlas) then out.atlas = atlas end
    end
    if c then
        local tc = _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[c]
        out.coords = tc and { tc[1], tc[2], tc[3], tc[4] } or FALLBACK_COORDS[c]
    end
    return out
end

-- Builds a size x size framed portrait; frame:Set(race, class, sex, name).
function Portrait.Build(skin, parent, size, Kit)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.back = Kit.Fill(skin, f, "BACKGROUND", "trim"); f.back:SetAllPoints(f)
    f.inner = f:CreateTexture(nil, "BORDER"); f.inner:SetPoint("TOPLEFT", 1, -1); f.inner:SetPoint("BOTTOMRIGHT", -1, 1)
    Kit.Paint(f.inner, { 0.05, 0.05, 0.05 }, 1)
    f.face = f:CreateTexture(nil, "ARTWORK"); f.face:SetPoint("TOPLEFT", 2, -2); f.face:SetPoint("BOTTOMRIGHT", -2, 2)
    f.initial = f:CreateFontString(nil, "OVERLAY")
    f.initial:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(10, math.floor(size * 0.45)), "")
    f.initial:SetPoint("CENTER"); f.initial:SetTextColor(0.66, 0.6, 0.52, 1)
    function f:Set(race, class, sex, name, hideName)
        local r = Portrait.Resolve(race, class, sex)
        self.face:SetTexCoord(0, 1, 0, 1)
        self.initial:SetText("")
        if r.atlas and self.face.SetAtlas then
            self.face:SetAtlas(r.atlas); self.face:Show(); self.kind = "atlas"
        elseif r.coords then
            self.face:SetTexture(CLASS_SHEET); self.face:SetTexCoord(r.coords[1], r.coords[2], r.coords[3], r.coords[4])
            self.face:Show(); self.kind = "class"
        else
            self.face:Hide(); self.kind = "unknown"
            self.initial:SetText(hideName and "?" or (name and tostring(name):sub(1, 1):upper() or "?"))
        end
        return self.kind
    end
    return f
end
