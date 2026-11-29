-- Dev.20 artwork and navigation: page header art, winter paintings, raid banner,
-- profession icons, enemy dossier bounty details and links. Optional arg 1: an
-- older add-on folder to check that it ignores Tactical Map traffic.
local H=dofile('tests/harness/wow.lua')
local function at(y,m,d) return os.time({year=y,month=m,day=d,hour=12}) end
local w=H.World({now=at(2026,12,10)})
w:AddMember({name='Grom Warcry',rank=0,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(10)
local K=c.env.KWC;local W=K.WarRoom2
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function textures(fragment) local n={};for _,o in ipairs(c.allWidgets) do if o.kind=='Texture' and type(o.texture)=='string' and o.texture:find(fragment,1,true) and visible(o) then n[#n+1]=o end end;return n end
local function button(label) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and visible(o) and o.scripts.OnClick then return o end end end
local function click(label) local b=button(label);if b then b.scripts.OnClick(b);w:Advance(0.5);return true end end
local function has(fragment) for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and visible(o) and (o:GetText() or ''):find(fragment,1,true) then return o end end end
local function exists(path) local f=io.open((path:gsub('^Interface\\AddOns\\',''):gsub('\\','/'))..'.tga','rb');if f then f:close();return true end end

W.Show('dashboard');W.Frame():SetSize(1180,760);W.FitWindow()
for _,case in ipairs({{'pvp','RallyBanner'},{'records','RecordsArt'},{'lfg','EmptyGroup'},{'raids','EmptyGroup'},{'services','EmptyGroup'},{'alerts','Nav_Alerts'}}) do
 W.Show(case[1]);w:Advance(0.5);W.UpdateHeaderArtwork()
 H.Check(case[1]..' header shows its own illustration',W.headerCrest:IsShown() and W.headerCrest.texture:find(case[2],1,true)~=nil and exists(W.headerCrest.texture),W.headerCrest.texture)
end
W.Show('dashboard');w:Advance(1)
local d=W.pages.dashboard;local content=d.content
local set=content.SetHeight;content.SetHeight=function(self,h) if h~=self.height then set(self,h) end end
content.width=918;d:Layout();w:Advance(1)
local camp=textures('DashboardWelcome')[1]
H.Check('the winter greeting sits on the camp painting',camp~=nil and exists(camp.texture))
local uv=camp and camp.texcoord
H.Check('painting is cropped, not stretched',(function() K.WinterVeil.Cover({SetTexCoord=function(_,a,b,t,bt) uv={a,b,t,bt} end},918,84,4,0.58);return math.abs((uv[4]-uv[3])-4/(918/84))<1e-6 and uv[3]>=0 and uv[4]<=1 end)())
K.WinterVeil.SetEnabled(false);w:Advance(1)
H.Check('winter paintings leave with the season switch',#textures('DashboardWelcome')==0)
W.Show('settings');w:Advance(1);H.Check('no tutorial painting while decorations are off',#textures('TutorialWelcome')==0)
K.WinterVeil.SetEnabled(true);W.Show('settings');W.pages.settings:Update();w:Advance(1)
H.Check('tutorial painting returns in season',#textures('TutorialWelcome')==1)

K.Operations.AddBounty('x',{target='Rival Orc',location='Ashenvale',reason='r',reward='5 gold'});w:Advance(5)
w:Fire(c,'CHAT_MSG_ADDON','KWC3','2;WORLDKB;Rival Orc;Hillsbrad Foothills','GUILD','Ash Ember');w:Advance(2)
K.PersonalPvP.SetWatched('Rival Orc',true)
W.Show('pvp');w:Advance(1);click('Enemies')
local labelled=false
for _,o in ipairs(c.allWidgets) do local s=o.text and type(o.text)=='string' and o.text;if s and s:find('Rival Orc  [WATCHED]  [BOUNTY]',1,true) and o:IsVisible() then labelled=true end end
H.Check('watched enemies and their contracts are labelled in words, with where they were last reported',labelled,c.errors[1])
H.Check('the dossier shows the board contract',has('Bounty board')~=nil and has('5 gold')~=nil)
H.Check('and opens it',click('Open contract') and W.Current().id=='bounties' and has('BOUNTY  -  ACTIVE')~=nil)
click('More options')
H.Check('a contract links back to the enemy record',click('Enemy record') and W.Current().id=='pvp' and has('Guild reports')~=nil)

W.Show('raids');w:Advance(1);K.RaidSignup.Create('Garrison of the Ashen Watch','Saturday 20:00');w:Advance(2);W.pages.raids:Update();w:Advance(1)
local banner=textures('GenericBanner')
H.Check('a selected raid shows the generic banner only',#banner==1 and exists(banner[1].texture) and #textures('MoltenCore')==0,#banner)

local shared=assert(K.GuildServices.Context())
shared.characters[K.CurrentGuildMember('Ash Ember')]={professions={Alchemy={rank=300,at=c.env.time(),recipes={{id=1,item=2}}}}}
W.Show('services');w:Advance(1)
H.Check('profession filters use the game icons',#textures('Interface\\Icons\\Trade_Alchemy')>=1 and #textures('Trade_Mining')>=1,c.errors[1])
for _,case in ipairs({{900,560},{1180,760},{1600,960}}) do
 W.Show('dashboard');W.Frame():SetSize(case[1],case[2]);W.FitWindow()
 for _,p in ipairs({'dashboard','cta','bounties','pvp','leaderboards','records','lfg','services','raids','alerts','settings'}) do W.Show(p);w:Advance(0.3) end
 H.Check(('all pages run at %dx%d'):format(case[1],case[2]),#c.errors==0,table.concat(c.errors,'|'):sub(1,300))
end

if arg[1] then
 local m=H.World()
 m:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'});m:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
 local new=m:Client('Grom Warcry');new.mapID,new.mapX,new.mapY=1424,0.4,0.5;m:LoadAddon(new,'KeepersWarCommand');m:Login(new)
 local old=m:Client('Ash Ember');m:LoadAddon(old,arg[1]);m:Login(old);m:Advance(20)
 new.env.KWC.TacticalMap.Set('share',true);m:Advance(90)
 new.env.KWC.Operations.AddBounty('Mixed',{target='Mixed Target',location='',reason='',reward=''});m:Advance(30)
 local synced=false;for _,b in ipairs(old.env.KWCDB.bounties) do if b.details and b.details.target=='Mixed Target' then synced=true end end
 H.Check('an older build ignores map traffic and keeps syncing',old.env.KWC.TacticalMap==nil and synced and #old.errors==0 and #new.errors==0,table.concat(old.errors,'|'))
end
os.exit(H.Summary('dev20_ui') and 0 or 1)
