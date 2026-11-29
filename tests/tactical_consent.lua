-- Location sharing defaults and consent: new installs, existing players, earlier
-- choices, reloads, character and guild changes, instances and combat.
local H=dofile('tests/harness/wow.lua')
local MEMBERS={{'Grom Warcry',1,'0B'},{'Ash Ember',3,'0A'},{'Lok Tar',3,'0D'}}
local function world()
 local w=H.World()
 for _,m in ipairs(MEMBERS) do w:AddMember({name=m[1],rank=m[2],guid='Player-1-000000'..m[3]}) end
 return w
end
-- A client that records every map message it sends.
local function boot(w,name,saved,prepare)
 local c=w:Client(name,{saved=saved});c.mapID,c.mapX,c.mapY=1424,0.40,0.50
 c.combat=false;c.sentMap={}
 if prepare then prepare(c) end
 w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080)
 c.env.InCombatLockdown=function() return c.combat end
 local send=c.env.C_ChatInfo.SendAddonMessage
 c.env.C_ChatInfo.SendAddonMessage=function(p,msg,...) if p=='KWCTMAP1' then c.sentMap[#c.sentMap+1]=msg end;return send(p,msg,...) end
 w:Login(c);w:Advance(20);return c
end
local function T(c) return c.env.KWC.TacticalMap end
local function positions(c,from) local n=0;for i=(from or 0)+1,#c.sentMap do if c.sentMap[i]:sub(1,1)=='P' then n=n+1 end end;return n end
local function notice(c) local f=T(c).Notice();return f and f:IsShown() and f or nil end
local function click(button) button.scripts.OnClick(button) end
local function existing(map) return {KWCDB={settings={tutorialSeen=true,tacticalMap=map}}} end
local function said(c,text) local n=0;for _,line in ipairs(c.printed) do if line:find(text,1,true) then n=n+1 end end;return n end
local errors={}
local function done(w) for _,c in ipairs(w.clients) do for _,e in ipairs(c.errors) do errors[#errors+1]=e end end end

-- New installation
local w=world();local c=boot(w,'Grom Warcry')
local s=T(c).Settings()
H.Check('a new install defaults to sharing, world map and minimap on',s.share and s.world and s.mini and c.env.KWCDB.settings.tacticalMap.newInstall==true)
local f=notice(c)
H.Check('the default is disclosed on screen and in chat',f~=nil and f.heading:GetText()=='Location sharing is on' and said(c,'location sharing is on')==1,f and f.heading:GetText())
w:Advance(60);H.Check('nothing is sent while the notice is unread',positions(c)==0,positions(c))
click(f.close);w:Advance(20)
H.Check('after reading it, the default shares',positions(c)>0 and not notice(c) and c.env.KWCDB.settings.tacticalMap.share==nil,positions(c))
local saved=w:Saved(c,{'KWCDB'});w:Drop(c);c=boot(w,'Grom Warcry',saved);w:Advance(20)
H.Check('after a restart it still shares without asking again',positions(c)>0 and not notice(c))
done(w)

w=world();c=boot(w,'Grom Warcry');click(notice(c).no);local n=#c.sentMap;w:Advance(60)
H.Check('turning it off from the new-install notice sends nothing',positions(c)==0 and T(c).Settings().share==false)
saved=w:Saved(c,{'KWCDB'});w:Drop(c);c=boot(w,'Grom Warcry',saved);w:Advance(40)
H.Check('and stays off after a restart, without a notice',positions(c)==0 and not notice(c) and not T(c).Settings().share)
done(w)

-- Existing player who never chose
for _,case in ipairs({{'an upgrade from a build without the map',existing(nil)},{'an upgrade from 2.0.6 with display settings only',existing({names=true})}}) do
 w=world();c=boot(w,'Grom Warcry',case[2]);w:Advance(60)
 f=notice(c)
 H.Check(case[1]..': asked to choose',f~=nil and f.heading:GetText():find('Share your location',1,true)~=nil and not T(c).Settings().share)
 H.Check(case[1]..': nothing is sent before a choice',positions(c)==0 and T(c).Status().state:find('choose',1,true)~=nil,positions(c))
 click(f.close);w:Advance(60)
 H.Check(case[1]..': closing the notice is not consent',positions(c)==0 and not notice(c))
 saved=w:Saved(c,{'KWCDB'});w:Drop(c);c=boot(w,'Grom Warcry',saved)
 H.Check(case[1]..': asked again at the next login',notice(c)~=nil and positions(c)==0)
 click(notice(c).yes);w:Advance(20)
 H.Check(case[1]..': choosing to share starts sharing',positions(c)>0 and c.env.KWCDB.settings.tacticalMap.share==true)
 saved=w:Saved(c,{'KWCDB'});w:Drop(c);c=boot(w,'Ash Ember',saved);w:Advance(20)
 H.Check(case[1]..': the choice covers another character on the account',positions(c)>0 and not notice(c))
 done(w)
end
w=world();c=boot(w,'Grom Warcry',existing(nil));click(notice(c).no);w:Advance(40)
saved=w:Saved(c,{'KWCDB'});w:Drop(c);c=boot(w,'Grom Warcry',saved);w:Advance(40)
H.Check('declining is remembered and never asked again',positions(c)==0 and not notice(c) and c.env.KWCDB.settings.tacticalMap.share==false)
done(w)

-- Explicit choices from earlier builds
for _,case in ipairs({
 {'a 2.0.6 opt-out',{share=false}},
 {'an opt-out with an old guild recorded',{share=false,shareGuild='999'}},
 {'a Dev.22 disabled map',{enabled=false,share=true,shareGuild='4242'}},
}) do
 w=world();c=boot(w,'Grom Warcry',existing(case[2]));w:Advance(60)
 H.Check(case[1]..' stays off and is not asked',positions(c)==0 and not notice(c) and T(c).Settings().share==false,positions(c))
 c.guildID=999;w:Fire(c,'PLAYER_GUILD_UPDATE');w:Fire(c,'GUILD_ROSTER_UPDATE');w:Advance(60)
 H.Check(case[1]..' stays off in another guild',positions(c)==0 and not T(c).Settings().share)
 done(w)
end
w=world();c=boot(w,'Grom Warcry',existing({share=true,shareGuild='4242'}));w:Advance(20)
H.Check('a 2.0.6 opt-in for this guild keeps sharing, and is only told about other add-ons',positions(c)>0 and notice(c) and notice(c).mode=='interop' and c.env.KWCDB.settings.tacticalMap.shareGuild==nil,tostring(c.env.KWCDB.settings.tacticalMap.shareGuild))
c.guildID=999;w:Fire(c,'PLAYER_GUILD_UPDATE');w:Fire(c,'GUILD_ROSTER_UPDATE');n=#c.sentMap;w:Advance(60)
H.Check('and the choice follows the player to a new guild',positions(c,n)>0 and T(c).Settings().share)
done(w)
w=world();c=boot(w,'Grom Warcry',existing({share=true,shareGuild='1111'}));w:Advance(60)
H.Check('an opt-in given in another guild is asked again before sending',positions(c)==0 and notice(c)~=nil,positions(c))
done(w)

-- No notice and no broadcast in instances, loading or combat
w=world();c=boot(w,'Grom Warcry',existing(nil),function(c) c.instance='raid' end);w:Advance(40)
H.Check('no notice inside an instance',not notice(c) and positions(c)==0)
c.instance=nil;w:Fire(c,'PLAYER_ENTERING_WORLD');w:Advance(10)
H.Check('the notice appears in the open world',notice(c)~=nil)
click(notice(c).yes);w:Advance(10)
for _,kind in ipairs({'party','pvp','arena','scenario'}) do
 c.instance=kind;w:Fire(c,'PLAYER_ENTERING_WORLD');n=#c.sentMap;w:Advance(40)
 H.Check('no position is sent in instance type '..kind,positions(c,n)==0,positions(c,n))
 c.instance=nil;w:Fire(c,'PLAYER_ENTERING_WORLD');w:Advance(10)
end
w:Fire(c,'PLAYER_LEAVING_WORLD');n=#c.sentMap;w:Advance(40)
H.Check('no position is sent during a loading screen',positions(c,n)==0)
done(w)
local w2=world();c=boot(w2,'Grom Warcry',existing({share=false}))
c.env.KWCDB.settings.tacticalMap={};c.combat=true;w2:Advance(20)
H.Check('the notice waits for combat to end',not notice(c) and positions(c)==0)
c.combat=false;w2:Advance(10);H.Check('and appears afterwards',notice(c)~=nil)
c.env.SlashCmdList.KWCTACTICALMAP('share off');w2:Advance(5)
H.Check('answering by slash command closes it',not notice(c) and not T(c).Settings().share)
done(w2)
H.Check('no Lua errors',#errors==0,errors[1])
os.exit(H.Summary('tactical_consent') and 0 or 1)
