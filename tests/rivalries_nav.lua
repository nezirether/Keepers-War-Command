-- Standalone War Room: Guild Rivalries is a visible navigation entry below Bounty Board for ordinary members.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=5,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(5)
local K=c.env.KWC;local W=K.WarRoom2
W.Show('dashboard');W.Frame():SetSize(1180,760);W.FitWindow();w:Advance(0.5)
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local labels={}
for _,o in ipairs(c.allWidgets) do
 if o.kind=='Button' and o.page and visible(o) then labels[#labels+1]={id=o.page.id,y=select(5,o:GetPoint(1))} end
end
table.sort(labels,function(a,b) return (a.y or 0)>(b.y or 0) end)
local order={};for _,l in ipairs(labels) do order[#order+1]=l.id end
local joined=table.concat(order,',')
H.Check('Guild Rivalries sits directly below Bounty Board for an ordinary member',joined:find('bounties,rivalries',1,true)~=nil,joined)
for _,id in ipairs({'dashboard','leaderboards','pvp','bounties','cta','records','alerts','settings'}) do
 H.Check('nav entry still present: '..id,(','..joined..','):find(','..id..',',1,true)~=nil,joined)
end
K.Rivalries.Status=function() return {available=true} end
K.Rivalries.List=function() return {{key='g1',name='Nightfall',kills=40,deaths=10,kd=4,members=6,lastSeen=c.env.time()-60}} end
K.Rivalries.Dossier=function() return {key='g1',name='Nightfall',kills=40,deaths=10,kd=4,zones={},hunters={},members={},unattributed={kills=0,deaths=0}} end
K.Rivalries.MemberStandings=function() return {{name='Grom Warcry',kills=7,rivalGuilds=1,rivals={{key='g1',name='Nightfall',kills=7}}}} end
W.Show('rivalries');w:Advance(0.5)
local page=W.pages.rivalries
H.Check('rivalries page opens from the War Room route',W.Current and W.Current()==page or page.state~=nil)
H.Check('guild list renders for an ordinary member',page.state.total==1 and page.state.mode=='guilds')
H.Check('priority control is hidden for a non-officer',not (function() for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and type(o.text)=='table' and o.text.GetText and o.text:GetText()=='Mark priority rival' and visible(o) then return true end end end)())
for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and type(o.text)=='table' and o.text.GetText and o.text:GetText()=='Our hunters' and visible(o) then o.scripts.OnClick(o) end end;w:Advance(0.3)
H.Check('Our hunters mode lists kill-only standings',page.state.mode=='members' and page.state.total==1)
local function text(fragment) for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and visible(o) and (o:GetText() or ''):find(fragment,1,true) then return true end end end
H.Check('Our hunters header and detail labels are contextual',text('GUILDMATE · OBSERVED KILLS') and not text('RIVAL GUILD · LIFETIME') and text('Kills by guild (observed)'))
K.Rivalries.MemberStandings=function() return {} end;page:Update()
H.Check('empty hunters detail does not ask to select anything',text('No hunter to show') and not text('Select a rivalry'))
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('rivalries_nav') and 0 or 1)
