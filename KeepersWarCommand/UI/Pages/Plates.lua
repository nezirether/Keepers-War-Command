-- Shared faction plate helpers for War Room pages: the faction's own row and header plates (existing
-- Media/WarRoom3 art, Horde copper or Alliance gold trim), sliced so corners keep their proportions.
local K=KWC
local Kit,S,P=K.Kit,K.WarRoomSkin,K.WarRoomPages
local OWNER=S.OWNER

local ROOT='Interface\\AddOns\\KeepersWarCommand\\Media\\WarRoom3\\'

function P.FactionFolder()
 local f=UnitFactionGroup and UnitFactionGroup('player')
 return (f=='Horde' or f=='Alliance') and f or 'Shared'
end
function P.PlatePath(name,folder) return ROOT..(folder or P.FactionFolder())..'\\'..name end

-- Three horizontal slices of one texture: end caps keep their proportions, the plain middle stretches.
function P.Slices(frame,layer,sub)
 local t={}
 for i=1,3 do t[i]=frame:CreateTexture(nil,layer,nil,sub) end
 t[1]:SetPoint('TOPLEFT');t[1]:SetPoint('BOTTOMLEFT')
 t[3]:SetPoint('TOPRIGHT');t[3]:SetPoint('BOTTOMRIGHT')
 t[2]:SetPoint('TOPLEFT',t[1],'TOPRIGHT');t[2]:SetPoint('BOTTOMRIGHT',t[3],'BOTTOMLEFT')
 return t
end
function P.FitSlices(t,path,capL,capR,srcW,srcH,width,height)
 local scale=height/srcH
 local left=math.max(1,capL*scale)
 local right=math.max(1,math.min(capR*scale,width*0.45))
 local u1,middleEnd=capL/srcW,1-capR/srcW
 local u2=1-(right/scale)/srcW
 if t.file~=path then for i=1,3 do t[i]:SetTexture(path) end;t.file=path end
 t[1]:SetWidth(left);t[3]:SetWidth(right)
 t[1]:SetTexCoord(0,u1,0,1);t[2]:SetTexCoord(u1,middleEnd,0,1);t[3]:SetTexCoord(u2,1,0,1)
end
function P.TintSlices(t,r,g,b) for i=1,3 do t[i]:SetVertexColor(r,g,b,1) end end

-- Ornate page header: the faction plate with the textless faction scene fading in from the right and live
-- title text. plateName is a WarRoom3 plate such as 'world_pvp_header'.
function P.FactionHeader(parent,plateName,height)
 height=height or 56
 local f=CreateFrame('Frame',nil,parent);f:SetHeight(height)
 f.plateName=plateName
 f.plate=P.Slices(f,'BACKGROUND',1)
 f.art=f:CreateTexture(nil,'BACKGROUND',nil,2);f.art:SetPoint('TOPRIGHT',f,'TOPRIGHT',-2,0)
 f.title=Kit.Text(f,OWNER,'display',21,'text');f.title:SetJustifyH('LEFT')
 f.note=S.Text(f,'small','muted');f.note:SetJustifyH('LEFT')
 if f.title.SetShadowOffset then f.title:SetShadowOffset(1,-1);f.title:SetShadowColor(0,0,0,1) end
 function f:Layout(width)
  width=width or self:GetWidth()
  if not width or width<=0 then width=620 end
  P.FitSlices(self.plate,P.PlatePath(self.plateName),20,20,512,64,width,height)
  local faction=UnitFactionGroup and UnitFactionGroup('player')
  local scene=(faction=='Alliance' and 'AllianceHeader') or (faction=='Horde' and 'HordeHeader') or nil
  self.art:SetShown(scene~=nil and width>=520)
  if scene then self.art:SetTexture(Kit.MEDIA..scene);self.art:SetSize(512*height/64,height) end
  self.title:ClearAllPoints();self.title:SetPoint('TOPLEFT',self,'TOPLEFT',20,-8);self.title:SetWidth(math.max(1,width-40))
  self.note:ClearAllPoints();self.note:SetPoint('TOPLEFT',self,'TOPLEFT',20,-height+20);self.note:SetWidth(math.max(1,width-40))
 end
 function f:Set(title,note) self.title:SetText(title or '');self.note:SetText(note or '') end
 f:HookScript('OnSizeChanged',function(self,w) self:Layout(w) end)
 f:Layout(620)
 return f
end
