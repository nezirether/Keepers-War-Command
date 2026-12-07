-- Dev.16: Bounty Board table and contract detail, Calls to Arms empty states.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(8)
local K=c.env.KWC;local W=K.WarRoom2
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function find(label)
 for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and o:GetText()==label and visible(o) then return o end end
end
local function click(label)
 for _,o in ipairs(c.allWidgets) do
  if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and visible(o) and o.scripts.OnClick then o.scripts.OnClick(o);return true end
 end
end

-- Calls to Arms, empty
W.Show('cta');w:Advance(1)
H.Check('empty Calls to Arms explains itself and offers the action',find('No calls to arms yet')~=nil and find('How Calls to Arms work')~=nil and find('Post a call')~=nil and find('Rally and resolve')~=nil,c.errors[1])
H.Check('response names match the real buttons',(function() for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and (o:GetText() or ''):find('Coming, Maybe or Busy',1,true) then return true end end end)()==true)
H.Check('the offer opens the compose form',click('Create a call to arms') and find('Publish to guild')~=nil)
K.Operations.DetailedCTA('Hillsbrad Foothills','Hold the bridge',3,5,'HIGH','','');w:Advance(8)
click('Cancel');W.Show('cta');w:Advance(1)
H.Check('a call replaces the empty state',find('No calls to arms yet')==nil and find('Hillsbrad Foothills  -  Hold the bridge')~=nil)
click('Closed');w:Advance(1)
H.Check('a filtered empty list says so',find('No matching calls')~=nil)
click('Active');w:Advance(1)

-- Bounties
W.Show('bounties');w:Advance(1)
H.Check('empty board offers posting',find('The board is clear')~=nil and click('Post a bounty')==true,c.errors[1])
click('Cancel');w:Advance(0.5)
K.Operations.AddBounty('x',{target='Aurelius Emberwarden',location='Ashenvale',reason='Camping',reward='25 gold'});w:Advance(8)
W.Show('bounties');w:Advance(1)
local function row()
 for _,o in ipairs(c.allWidgets) do if o.location and o.item and visible(o) then return o end end
end
local r=assert(row(),'bounty row')
r:SetSize(640,42);w:Advance(0.5)
local function left(text) local _,_,_,x=text:GetPoint();return x end
H.Check('wide rows read as ordered columns',r.tabled==true and left(r.title)<left(r.sub) and left(r.sub)<left(r.location) and left(r.location)<left(r.meta) and left(r.meta)<left(r.meta2))
H.Check('columns stay inside the row',left(r.meta2)+r.meta2:GetWidth()<=640-10,left(r.meta2)+r.meta2:GetWidth())
H.Check('columns show saved values only',r.sub:GetText():find('25 gold',1,true)~=nil and r.location:GetText()=='Ashenvale')
r:SetSize(400,42);w:Advance(0.5)
H.Check('narrow rows return to the stacked layout',r.tabled==nil and select(1,r.meta:GetPoint())=='TOPRIGHT' and select(1,r.location:GetPoint())=='RIGHT')

for _,case in ipairs({{900,false},{1180,true},{1600,true}}) do
 local width=case[1]
 W.Show('bounties');W.Frame():SetSize(width,700);W.FitWindow()
 local page=W.pages.bounties
 page.host.width=width-262
 W.Show('bounties',{select=K and c.env.KWCDB.bounties[1].id});w:Advance(1)
 page.host.width=width-262;page:Update();w:Advance(0.5)
 -- The toolbar's New bounty button is visible only while the board is.
 local list,detail=find('BOUNTY  -  ACTIVE')~=nil,find('New bounty')~=nil
 H.Check(('window %d: contract detail %s the board'):format(width,case[2] and 'sits beside' or 'replaces'),list and detail==case[2] and #c.errors==0,tostring(list)..' '..tostring(detail)..' '..tostring(c.errors[1]))
end
H.Check('contract actions remain available',find('Report Sighting')~=nil and find('Claim Kill')~=nil and find('Contribute Gold')~=nil)
H.Check('no Lua errors',#c.errors==0,table.concat(c.errors,'|'))
os.exit(H.Summary('pages_dev16') and 0 or 1)
