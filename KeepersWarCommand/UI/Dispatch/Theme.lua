-- War Room Dispatch Board: faction palettes, one geometry grid and text primitives.
-- Presentation only. No saved fields, no third-party art, no runtime rotation or
-- tiling: every surface is a flat matte fill so the board renders on any client.
local K=KWC
local B=K.Dispatch or {};K.Dispatch=B
local T={};B.Theme=T

T.geometry={
 normal={w=1040,h=680},compact={w=760,h=560},
 margin=24,         -- viewport margin required before the normal size is used
 bar=48,rail=156,inset=20,
 row=40,portrait=30,footer=40,header=76,colHeader=24,
 dossier=216,gap=12,pager=150,seam=2,edge=2,
}

local function rgb(hex) return {tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255} end
T.palettes={
 Horde={name='Horde',frame=rgb('29221F'),trim=rgb('966044'),inset=rgb('4E191B'),
  surface=rgb('0F0C0B'),row=rgb('171210'),rowAlt=rgb('1B1513'),rail=rgb('201915'),
  text=rgb('E8DCCB'),muted=rgb('A8978A'),accent=rgb('C9835A'),shadow=rgb('070504')},
 Alliance={name='Alliance',frame=rgb('202B3A'),trim=rgb('A58B55'),inset=rgb('26365C'),
  surface=rgb('0B0E13'),row=rgb('11161D'),rowAlt=rgb('151B24'),rail=rgb('18212D'),
  text=rgb('E6E8EC'),muted=rgb('97A2B3'),accent=rgb('C7AC6C'),shadow=rgb('04060A')},
}
T.medal={rgb('C9A24A'),rgb('B4BAC2'),rgb('A8693F')} -- 2px row-edge insets beside explicit numerals
T.warn=rgb('D9A441')

function T.Faction()
 local f=UnitFactionGroup and UnitFactionGroup('player')
 return T.palettes[f] or T.palettes.Horde,(T.palettes[f] and f or 'Horde')
end

-- Display face ~26px; body falls back to the client font for every locale.
function T.Font(size,flags)
 return STANDARD_TEXT_FONT or 'Fonts\\FRIZQT__.TTF',size,flags
end

function T.Fill(parent,layer,c,a)
 local t=parent:CreateTexture(nil,layer or 'BACKGROUND')
 T.Paint(t,c,a)
 return t
end
function T.Paint(t,c,a)
 if not c then return end
 if t.SetColorTexture then t:SetColorTexture(c[1],c[2],c[3],a or 1)
 else t:SetTexture('Interface\\Buttons\\WHITE8X8');t:SetVertexColor(c[1],c[2],c[3],a or 1) end
end

function T.Text(parent,size,c,justify,layer)
 local fs=parent:CreateFontString(nil,layer or 'OVERLAY')
 fs:SetFont(T.Font(size))
 if c then fs:SetTextColor(c[1],c[2],c[3],1) end
 fs:SetJustifyH(justify or 'LEFT')
 if fs.SetWordWrap then fs:SetWordWrap(false) end
 return fs
end

-- Ellipsize by measured width on character boundaries (UTF-8 safe).
function T.Fit(fs,text,width)
 text=tostring(text or '')
 fs:SetText(text)
 if width<=0 or fs:GetStringWidth()<=width then return text,false end
 local chars={}
 for ch in text:gmatch('[%z\1-\127\194-\244][\128-\191]*') do chars[#chars+1]=ch end
 local lo,hi,best=0,#chars,0
 while lo<=hi do
  local mid=math.floor((lo+hi)/2)
  fs:SetText(table.concat(chars,'',1,mid)..'...')
  if fs:GetStringWidth()<=width then best=mid;lo=mid+1 else hi=mid-1 end
 end
 local out=table.concat(chars,'',1,best)..'...'
 fs:SetText(out)
 return out,true
end

-- Matte bezel + shadow seam: the fallback frame treatment (no art required).
function T.Bezel(f,pal,inset)
 local e=T.geometry.edge
 local function bar(point1,point2,w,h,c)
  local t=T.Fill(f,'BORDER',c);t:SetPoint(point1);t:SetPoint(point2)
  if w then t:SetWidth(w) end if h then t:SetHeight(h) end
  return t
 end
 bar('TOPLEFT','TOPRIGHT',nil,e,pal.trim);bar('BOTTOMLEFT','BOTTOMRIGHT',nil,e,pal.trim)
 bar('TOPLEFT','BOTTOMLEFT',e,nil,pal.trim);bar('TOPRIGHT','BOTTOMRIGHT',e,nil,pal.trim)
 if inset then -- narrow standard inset just inside the trim
  local i=T.Fill(f,'BORDER',pal.inset);i:SetPoint('TOPLEFT',f,'TOPLEFT',e,-e);i:SetPoint('TOPRIGHT',f,'TOPRIGHT',-e,-e);i:SetHeight(3)
 end
end

-- Authored segmented readout: fixed digit cells sized to the widest digit
-- glyph, narrower separator slots, right-anchored in a fixed gutter.
function T.MeasureDigit(fs,size)
 fs:SetFont(T.Font(size))
 local widest=0
 for d=0,9 do fs:SetText(tostring(d));local w=fs:GetStringWidth() or 0;if w>widest then widest=w end end
 fs:SetText(',');local comma=fs:GetStringWidth() or 0
 return math.max(widest,4),math.max(math.min(comma,widest*0.6),2)
end

function T.Group(n)
 local s=tostring(n);local out=s:reverse():gsub('(%d%d%d)','%1,'):reverse()
 return (out:gsub('^,',''))
end

-- Approved pre-oriented faction art (private intake, 32-bit alpha TGA). Native
-- texture objects point straight at the files: no tiling, rotation or recolor.
-- Stretch happens only along a rail's long axis. When art is off, or a piece
-- fails to load, the matte bezel underneath remains the complete frame.
T.art=true
T.artRoot='Interface\\AddOns\\KeepersWarCommand\\Media\\Dispatch\\'
T.artPieces={'frame_top','frame_right','frame_bottom','frame_left','cap_tl','cap_tr','cap_br','cap_bl','standard_inset','nav_notch'}
function T.ArtPath(faction,piece)
 if faction~='Horde' and faction~='Alliance' then faction='Horde' end
 return T.artRoot..faction..'\\'..piece..'.tga'
end
