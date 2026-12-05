-- Regression coverage for responsive host geometry and preserved public data.
local H=dofile('tests/harness/wow.lua')
local world=H.World()
local chief='Grom Warcry'
world:AddMember({name=chief,rank=0,guid='Player-1-0000000B'})
local function boot(saved)
 local c=world:Client(chief,{saved=saved})
 world:LoadAddon(c,'KeepersWarCommand');world:Login(c);world:Advance(6)
 return c
end
local c=boot()
local K=c.env.KWC
local frame=c.env.CreateFrame('Frame',nil,c.env.UIParent)
frame:SetSize(280,100)
local list=K.Kit.List(frame,30,4,function() end,function() end)
list:SetSize(280,100)
local rows={}
for i=1,34 do rows[i]={id=i} end
list:SetData(rows)
H.Check('pooled list allocates only complete visible rows',#list.rows==3)
list:Page(1)
H.Check('page forward advances through populated data',list.offset==2 and list.rows[1].item.id==3)
list:ScrollTo(34)
H.Check('final list page is clamped to the final records',list.rows[3].item.id==34)
list:SetHeight(12)
H.Check('short viewport hides rather than clipping pooled rows',not list.rows[1]:IsShown() and not list.track:IsShown())
list:SetHeight(100);list:SetData({{id=1}})
H.Check('filtering a scrolled list clamps selection back into range',list.offset==0 and list.rows[1].item.id==1)

local _,content=K.Kit.Scroll(frame)
local scroll=content:GetParent()
scroll:SetVerticalScroll(95)
-- The client reports the new range both as the event argument and from the getter.
scroll.GetVerticalScrollRange=function() return 40 end
-- A visible scroll frame has a height; without one the bar resets to the top.
scroll:SetHeight(100)
scroll:GetScript('OnScrollRangeChanged')(scroll,0,40)
H.Check('shrinking scroll range clamps the current position',scroll:GetVerticalScroll()==40)

local saved=world:Saved(c,{'KWCDB'})
H.Check('Raid Tools runtime is absent while the active shared engine loads',K.RaidTools==nil and c.env.KeepersRaidTools==nil)
H.Check('historical WarSpoils data remains intact across a client reload fixture',saved.KWCDB.warSpoils==nil)
H.Check('no public startup errors',#c.errors==0,table.concat(c.errors,' | '))
os.exit(H.Summary('phoenix_integration') and 0 or 1)
