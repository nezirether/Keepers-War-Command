-- Bounty dossier usability (simulated): primary actions are pinned above the scroll area, gold contribution
-- is an inline entry, tabs hold the detail, identity is verified or a neutral native icon, never invented.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Iron Pact'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');c.guildID=4242
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(4)
local K=c.env.KWC
K.V3.Shell.SetEnabled(false)
local W=K.WarRoom2
local ok,id=K.Operations.AddBounty('Enemy Rogue',{target='Enemy Rogue',reward='50g',location='Ashenvale'})
H.Check('bounty posted',ok and id~=nil)
w:Advance(2)
W.Show('bounties',{select=id});w:Advance(1)
local page=W.pages.bounties
page.host.width=1000;page:Update()
local v=page.ViewParts()
H.Check('primary actions are pinned: Report Sighting, Claim Kill, Contribute Gold sit in the pinned header',
 v.btn.sight:GetParent()==v.actions and v.btn.claim:GetParent()==v.actions and v.btn.contribute:GetParent()==v.actions and v.actions:GetParent()==v.pin
 and v.btn.sight:IsShown() and v.btn.claim:IsShown() and v.btn.contribute:IsShown())
H.Check('actions are not inside the scrolling content',v.pin:GetParent()~=v.scroll and v.pin:GetParent()==v.scroll:GetParent())
-- Unknown target: neutral native bounty icon, no letter tile and no invented identity.
local face=v.card.portrait.face
H.Check('unknown enemy shows the neutral bounty icon, not a letter tile',(face:GetTexture() or ''):find('INV_Misc_Bone_HumanSkull',1,true)~=nil and (v.card.portrait.initial:GetText() or '')=='' and not v.card.portrait.badge:IsShown())
-- The list row uses the same native skull for an unknown target (never the generic parchment scroll).
v.listRef:SetSize(560,300);v.listRef:Refresh()
local row=v.listRef.rows[1]
H.Check('bounty list row shows the native skull for an unknown target and hides the parchment icon',row~=nil and row.portrait~=nil and (row.portrait.face:GetTexture() or ''):find('HumanSkull',1,true)~=nil and not row.icon:IsShown(),tostring(row and row.portrait))
-- Verified evidence: race face plus class badge.
K.EnemyIdentity.Remember('Enemy Rogue','Orc','ROGUE',2,60)
page:Update()
H.Check('verified enemy evidence upgrades the dossier to the race portrait with a class badge (or class icon where the atlas is absent)',v.card.portrait.kind=='both' or v.card.portrait.kind=='class' or v.card.portrait.kind=='race')
-- Inline gold contribution.
v.btn.contribute.scripts.OnClick(v.btn.contribute);page:Update()
H.Check('Contribute Gold opens an inline entry without leaving the pinned area',v.contrib:IsShown() and v.contrib:GetParent()==v.pin)
v.contribAmount:Set('25');page.Pledge();w:Advance(2)
local led=K.Operations.BountyLedger(id)
H.Check('contribution records a self-reported pledge in copper through the ledger',led and led.pledgedCopper==250000,tostring(led and led.pledgedCopper))
H.Check('the entry closes after a successful pledge',not v.contrib:IsShown())
-- Tabs
for _,tab in ipairs({'details','sights','combat','pot'}) do
 local session=page.ViewParts()
 local clicked=false
 for _,seg in ipairs(session.tabs.segs) do if seg.value==tab then seg.scripts.OnClick(seg);clicked=true end end
 H.Check('tab '..tab..' renders without errors',clicked and #c.errors==0,tostring(c.errors[1]))
end
-- Pot tab: member totals use native coin text and label pledges as self-reported and receipts as manual.
do
 local session=page.ViewParts()
 for _,seg in ipairs(session.tabs.segs) do if seg.value=='pot' then seg.scripts.OnClick(seg) end end
 w:Advance(0.5)
 local mine=session.mine and session.mine:IsShown()
 local function textOf(frame) local t={};for _,o in ipairs(c.allWidgets) do if o:IsVisible() and o.GetText then local x=o:GetText();if type(x)=='string' then t[#t+1]=x end end end;return table.concat(t,'\n') end
 local all=textOf()
 H.Check('the Pot tab shows the member bounty ledger section',mine)
 H.Check('pledges are labelled self-reported and receipts manual, never verified transfers',all:find('self-reported',1,true)~=nil and all:find('does not verify or move any gold',1,true)~=nil)
 H.Check('the Pot tab renders with no errors',#c.errors==0,tostring(c.errors[1]))
end
-- Partial identities from the enemy-identity engine: shown as far as they are known, never completed.
local E=K.EnemyIdentity
local PT=K.Design.Portrait
E.Remember('Enemy Mage',nil,'MAGE')
local idc=PT.AnyIdentity('Enemy Mage')
H.Check('a class-only record is returned as a partial identity (no race invented)',idc and idc.class=='MAGE' and idc.race==nil)
local lines=PT.Lines(idc)
H.Check('its tooltip states the class and that the race is not verified',lines[1]=='Mage' and lines[2]=='Race not verified')
E.Remember('Enemy Priest',nil,nil,nil,nil,'Horde')
local idf=PT.AnyIdentity('Enemy Priest')
local fl=PT.Lines(idf)
H.Check('a faction-only record says the faction and nothing more',idf and idf.faction=='Horde' and fl[1]=='Race and class not verified' and fl[2]=='Horde')
local probe=c.env.CreateFrame('Frame',nil,c.env.UIParent)
local pp=PT.Build(probe,30,{unknownIcon='Interface\\Icons\\INV_Misc_Bone_HumanSkull_01'})
H.Check('class-only identity paints the class icon alone',pp:Set(idc,'Enemy Mage')=='class')
H.Check('faction-only identity keeps the neutral native icon',pp:Set(idf,'Enemy Priest')==nil)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
print('bounty_dossier: done')
