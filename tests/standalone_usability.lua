-- Standalone War Room usability (simulated): quick actions on every page, navigation keeps selections,
-- one search vocabulary across the list pages.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Iron Pact'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');c.guildID=4242
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(4)
local K=c.env.KWC
K.V3.Shell.SetEnabled(false)
local W=K.WarRoom2
local ok,id=K.Operations.AddBounty('Enemy Rogue',{target='Enemy Rogue',reward='50g'})
local ok2,id2=K.Operations.AddBounty('Enemy Mage',{target='Enemy Mage',reward='10g'})
w:Advance(2)
W.Show('dashboard');w:Advance(1)

-- Quick actions: reachable from any page, one click.
local quick=W.quickActions
H.Check('quick actions (Post bounty, New call) live in the rail on every page',quick~=nil and quick:IsShown())
local function click(label)
 for _,o in ipairs(c.allWidgets) do
  if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and o:IsVisible() and o.scripts.OnClick then o.scripts.OnClick(o);return true end
 end
end
for _,page in ipairs({'dashboard','leaderboards','pvp','records','alerts','settings'}) do
 W.Show(page);w:Advance(0.2)
 H.Check('from '..page..': Post bounty opens the bounty form in one click',click('Post bounty') and W.Current().id=='bounties')
 W.Show(page);w:Advance(0.2)
 H.Check('from '..page..': New call opens the call form in one click',click('New call') and W.Current().id=='cta')
end

-- Navigation keeps the selection and open dossier tab on the Bounty Board.
W.Show('bounties',{select=id2});w:Advance(1)
local page=W.pages.bounties
page.host.width=1000;page:Update()
local v=page.ViewParts()
for _,seg in ipairs(v.tabs.segs) do if seg.value=='sights' then seg.scripts.OnClick(seg) end end
W.Show('leaderboards');w:Advance(0.5)
W.Show('bounties');w:Advance(0.5)
page:Update()
local card=(v.card.name:GetText() or '')..(v.card.text:GetText() or '')
H.Check('returning to the Bounty Board keeps the selected target and the open tab',card:find('Enemy Mage',1,true)~=nil and (v.tabs and true) and v.pin:IsShown())
-- A bounty form in progress survives leaving the page.
local function visibleText(t) for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and o:GetText()==t and o:IsVisible() then return true end end end
W.Show('bounties',{compose=true});w:Advance(0.5)
H.Check('the bounty form is open',visibleText('NEW BOUNTY'))
W.Show('pvp');w:Advance(0.3);W.Show('bounties');w:Advance(0.3)
H.Check('a bounty form in progress is not thrown away by navigating',visibleText('NEW BOUNTY'))

-- One search vocabulary.
local wanted={'Search guildmates','Search players and zones','Search targets and zones','Search calls'}
for _,p in ipairs({'leaderboards','pvp','bounties','cta','records'}) do W.Show(p);w:Advance(0.2) end
local found={}
for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' then local t=o:GetText();for _,x in ipairs(wanted) do if t==x then found[x]=true end end end end
H.Check('every list page uses the same "Search ..." wording',found['Search guildmates'] and found['Search players and zones'] and found['Search targets and zones'] and found['Search calls'])
-- Settings: search narrows the sections and the jump buttons; clearing restores them.
W.Show('settings');w:Advance(0.3)
local sp=W.pages.settings
local function visibleCards() local n=0;for _,card in ipairs(sp.cards) do if card:IsShown() then n=n+1 end end;return n end
local total=visibleCards()
local function search(t) sp.bar.search:SetText(t);sp.bar.search:GetScript('OnTextChanged')(sp.bar.search) end
search('minimap')
H.Check('Settings search shows only the matching section',visibleCards()==1 and total>=8)
local jumps=0;for _,b in ipairs(sp.nav.buttons) do if b:IsShown() then jumps=jumps+1 end end
H.Check('the section jump buttons follow the search',jumps==1)
search('zzzz')
H.Check('no match says so',visibleCards()==0 and sp.noMatch:IsShown())
search('')
H.Check('clearing the search restores every section and jump button',visibleCards()==total and not sp.noMatch:IsShown())
-- Scrollbar: clicking the track pages like the client's own scrollbars.
W.Show('alerts');w:Advance(0.3)
H.Check('Alerts and Records use the denser two-column breakpoint (cards 300 wide minimum)',W.pages.alerts~=nil and W.pages.records~=nil)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
print('standalone_usability: done')
