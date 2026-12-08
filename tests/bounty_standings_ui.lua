-- Bounty Board "Pledges" view: searchable guild contribution standings, native coins, manual/unverified labels.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=5,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(5)
local K=c.env.KWC;local W=K.WarRoom2
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function shown(fragment) for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and visible(o) and (o:GetText() or ''):find(fragment,1,true) then return o end end end
local function button(label) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and type(o.text)=='table' and o.text.GetText and o.text:GetText()==label and visible(o) then return o end end end
local seen={}
K.Operations.BountyContributionStandings=function(q,limit) seen={q,limit}
 local all={{rank=1,member='Ash',pledgedCopper=125000,payoutReceiptCopper=5000,manual=true,verified=false},
  {rank=2,member='Bram',pledgedCopper=0,payoutReceiptCopper=20000,manual=true,verified=false}}
 local out={};for _,r in ipairs(all) do if q=='' or r.member:lower():find(q,1,true) then out[#out+1]=r end end
 return {members=out,totalMembers=#out,manual=true,verified=false} end
W.Show('bounties');W.Frame():SetSize(1180,760);W.FitWindow();w:Advance(0.5)
local b=button('Pledges');H.Check('Pledges view is offered in the existing bounty toolbar',b~=nil)
b.scripts.OnClick(b);w:Advance(0.5)
local page=W.pages.bounties
H.Check('standings list opens with a bounded request',page.standing and page.standing.total==2 and seen[2]==50)
H.Check('members, pledges and manual labels are visible',shown('#1  Ash') and shown('self-reported') and shown('manual record') and shown('MANUAL PAYOUT RECORDS'))
H.Check('pledged and paid amounts use native coin text',shown('Pledged ') and shown('Paid '))
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
local view=page.ViewParts()
page.Update(page)
K.Operations.BountyContributionStandings=function() return nil,'Verified guild roster is not ready.' end
page.Update(page)
H.Check('engine refusal shows its reason, not data',page.standing.total==0 and page.standing.reason=='Verified guild roster is not ready.')
-- toolbar fit: four segments plus search and action stay inside the board at narrow window widths
for _,size in ipairs({{1180,760},{860,600},{720,560}}) do
 W.Frame():SetSize(size[1],size[2]);W.FitWindow();w:Advance(0.3);page.Update(page)
 local pb=button('Pledges');local ab=button('Active')
 local bw=W.Frame():GetWidth()
 H.Check('Active..Pledges segments stay inside the window at '..size[1]..'px',pb and ab and pb:GetRight() and pb:GetRight()<=W.Frame():GetRight()+1 and ab:GetLeft()>=W.Frame():GetLeft()-1)
end
b=button('Active');b.scripts.OnClick(b);w:Advance(0.5)
H.Check('returning to contracts restores the target heading',page.standingMode==nil and button('Pledges')~=nil)
H.Check('no Lua errors after switching back',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('bounty_standings_ui') and 0 or 1)
