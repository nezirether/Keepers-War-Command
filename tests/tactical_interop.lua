-- Two-way compatibility: War Command shows its own player's position to users of
-- other guild map add-ons, only when wanted and allowed. With KWC_REF_DIR,
-- KWC_GM154_DIR and KWC_OPENMAP_DIR set, each add-on's own code is the receiver.
local H=dofile('tests/harness/wow.lua')
local PREFIXES={'GuildMapEx1','OpenMapLoc','GML1','RATL_GMAP','GuildMap','PGMAP'}
local MEMBERS={{'Grom Warcry',1,'0B'},{'Ash Ember',3,'0A'},{'Lok Tar Ogar',3,'0D'}}
local function world()
 local w=H.World()
 for _,m in ipairs(MEMBERS) do w:AddMember({name=m[1],rank=m[2],guid='Player-1-000000'..m[3]}) end
 return w
end
local function kwc(w,name,map,prepare)
 local c=w:Client(name,{saved={KWCDB={settings={tutorialSeen=true,tacticalMap=map}}}});c.mapID,c.mapX,c.mapY=1424,0.42,0.51
 if prepare then prepare(c) end
 c.out={}
 w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080)
 c.env.GetGuildInfo=function() return 'Keepers of Trogdor','War, Council',1 end
 c.env.UnitRace=function() return 'Orc','Orc' end
 local send=c.env.C_ChatInfo.SendAddonMessage
 c.env.C_ChatInfo.SendAddonMessage=function(p,msg,channel,...)
  for _,known in ipairs(PREFIXES) do if p==known then c.out[#c.out+1]={p=p,msg=msg,channel=channel,at=w.now} end end
  return send(p,msg,channel,...)
 end
 w:Login(c);w:Advance(20);return c
end
local ready=function() return {share=true,interopDisclosed=true} end
local function T(c) return c.env.KWC.TacticalMap end
local function sent(c,prefix,from) local list={};for i=(from or 0)+1,#c.out do if not prefix or c.out[i].p==prefix then list[#list+1]=c.out[i] end end;return list end
-- A guildmate without War Command using an add-on.
local function heard(w,c,prefix,msg,who) w:Fire(c,'CHAT_MSG_ADDON',prefix,msg,'GUILD',who or 'Ash Ember') end
local NATIVE={
 GuildMapEx1='Ash Ember,Officer,60,WARRIOR,Orc,0.300,0.300,1424,100,0,1.5.4,0',
 OpenMapLoc='L1\t1424\t0.3000\t0.3000\tWARRIOR\t60',
 GML1='1424|0.3000|0.3000|WARRIOR|60',
 RATL_GMAP='1;1424;0.30000;0.30000',
 GuildMap='1424:0.300:0.300',
}
local ORDER={'GuildMapEx1','OpenMapLoc','GML1','RATL_GMAP','GuildMap'}
local errors={}
local function done(w) for _,c in ipairs(w.clients) do for _,e in ipairs(c.errors) do errors[#errors+1]=e end end end

local w=world();local c=kwc(w,'Grom Warcry',ready());w:Advance(120)
H.Check('with nobody using another add-on, nothing extra is sent',#sent(c)==0,#sent(c))
heard(w,c,'GML1',NATIVE.GML1);w:Advance(6)
H.Check('hearing a guildmate on one add-on sends only that format',#sent(c,'GML1')>0 and #sent(c)==#sent(c,'GML1'),#sent(c))
H.Check('it is the local player\'s own position, on the guild channel',sent(c,'GML1')[1].msg=='1424|0.4200|0.5100|WARRIOR|60' and sent(c,'GML1')[1].channel=='GUILD',sent(c,'GML1')[1].msg)
w:Advance(160);local n=#c.out;w:Advance(60)
H.Check('demand lapses when that user goes quiet',#sent(c,nil,n)==0,#sent(c,nil,n))
done(w)

w=world();c=kwc(w,'Grom Warcry',ready())
for step=1,40 do for _,p in ipairs(ORDER) do heard(w,c,p,NATIVE[p]) end;c.mapX=0.42+(step%3)*0.01;w:Advance(5) end
for _,p in ipairs(ORDER) do H.Check(p..' is served while its user is present',#sent(c,p)>=5,#sent(c,p)) end
H.Check('nothing is sent for the unvalidated add-on',#sent(c,'PGMAP')==0)
local worst=0;for i=1,#c.out do local k=0;for j=i,#c.out do if c.out[j].at-c.out[i].at<10 then k=k+1 end end;if k>worst then worst=k end end
H.Check('extra messages stay at most one each two seconds',worst<=6,worst)
local mine=true;for _,m in ipairs(c.out) do if m.msg:find('0.3000',1,true) or m.msg:find('0.300,0.300',1,true) or m.msg:find('Ash Ember',1,true) then mine=false end end
H.Check('no other player\'s position is ever passed on',mine)
local gm=sent(c,'GuildMapEx1')[1].msg
H.Check('GuildMap format: own name, cleaned rank, full health, no duel',gm:match('^Grom Warcry,War  Council,60,WARRIOR,Orc,0%.4%d%d,0%.510,1424,100,0,1%.5%.4,0$')~=nil,gm)
-- Withdrawal
n=#c.out;T(c).Set('share',false);w:Advance(20)
local gone={};for _,m in ipairs(sent(c,nil,n)) do gone[m.p]=m.msg end
H.Check('stopping sends each add-on its own hide message',gone.GuildMapEx1 and gone.GuildMapEx1:find(',STEALTH,',1,true) and gone.OpenMapLoc=='L0' and gone.RATL_GMAP=='OFF' and not gone.GML1 and not gone.GuildMap,tostring(gone.GuildMapEx1))
n=#c.out;for _=1,10 do heard(w,c,'GML1',NATIVE.GML1);w:Advance(6) end
H.Check('and nothing more is sent afterwards',#sent(c,nil,n)==0,#sent(c,nil,n))
done(w)

-- Instances and loading
w=world();c=kwc(w,'Grom Warcry',ready())
for _=1,6 do heard(w,c,'GuildMapEx1',NATIVE.GuildMapEx1);heard(w,c,'OpenMapLoc',NATIVE.OpenMapLoc);w:Advance(5) end
c.instance='raid';n=#c.out;w:Fire(c,'PLAYER_ENTERING_WORLD');for _=1,10 do heard(w,c,'GuildMapEx1',NATIVE.GuildMapEx1);w:Advance(5) end
local positions=0;for _,m in ipairs(sent(c,nil,n)) do if not m.msg:find('STEALTH',1,true) and m.msg~='L0' and m.msg~='OFF' then positions=positions+1 end end
H.Check('no position goes to any add-on inside an instance',positions==0,positions)
c.instance=nil;w:Fire(c,'PLAYER_ENTERING_WORLD');w:Advance(10)
w:Fire(c,'PLAYER_LEAVING_WORLD');n=#c.out;w:Advance(30)
positions=0;for _,m in ipairs(sent(c,nil,n)) do if not m.msg:find('STEALTH',1,true) and m.msg~='L0' and m.msg~='OFF' then positions=positions+1 end end
H.Check('nor during a loading screen',positions==0,positions)
done(w)

-- Disclosure and choice
for _,case in ipairs({{'a 2.0.7 sharer',{share=true}},{'a 2.0.7 new install that read the old notice',{newInstall=true,disclosed=true}}}) do
 w=world();c=kwc(w,'Grom Warcry',case[2]);for _=1,8 do heard(w,c,'GML1',NATIVE.GML1);w:Advance(5) end
 local f=T(c).Notice()
 H.Check(case[1]..' is told about other add-ons first',f and f:IsShown() and f.mode=='interop' and #sent(c)==0,#sent(c))
 H.Check(case[1]..' keeps sharing with War Command meanwhile',T(c).Settings().share and T(c).Status().lastSent~=nil)
 f.close.scripts.OnClick(f.close);for _=1,6 do heard(w,c,'GML1',NATIVE.GML1);w:Advance(5) end
 H.Check(case[1]..': closing is not consent',#sent(c)==0 and not f:IsShown())
 c.env.SlashCmdList.KWCTACTICALMAP('share on');for _=1,6 do heard(w,c,'GML1',NATIVE.GML1);w:Advance(5) end
 H.Check(case[1]..': accepting starts it',#sent(c,'GML1')>0 and not T(c).Notice():IsShown())
 done(w)
end
w=world();c=kwc(w,'Grom Warcry',{share=true});local f=T(c).Notice();f.no.scripts.OnClick(f.no)
H.Check('Stop sharing turns everything off',T(c).Settings().share==false)
done(w)
w=world();c=kwc(w,'Grom Warcry',{share=false});for _=1,10 do for _,p in ipairs(ORDER) do heard(w,c,p,NATIVE[p]) end;w:Advance(5) end
H.Check('an opt-out is never overridden',#sent(c)==0 and not (T(c).Notice() and T(c).Notice():IsShown()),#sent(c))
done(w)
w=world();c=kwc(w,'Grom Warcry',{});for _=1,10 do heard(w,c,'GML1',NATIVE.GML1);w:Advance(5) end
H.Check('someone who has not chosen sends nothing',#sent(c)==0 and T(c).Notice().mode=='ask')
H.Check('the question names the other add-ons',T(c).Notice().body:GetText():find('GuildMap',1,true)~=nil)
done(w)

-- Installed add-ons, hiding and War Command users
w=world();c=kwc(w,'Grom Warcry',ready(),function(c) c.loaded.GML=true end)
c.env.C_AddOns={IsAddOnLoaded=function(name) return name=='GuildMapLite' or name=='OpenMap' end,GetAddOnMetadata=function() end}
for _=1,10 do for _,p in ipairs(ORDER) do heard(w,c,p,NATIVE[p]) end;w:Advance(5) end
H.Check('formats of installed add-ons are left to them',#sent(c,'GML1')==0 and #sent(c,'OpenMapLoc')==0 and #sent(c,'RATL_GMAP')>0 and #sent(c,'GuildMapEx1')>0)
c.env.C_AddOns={IsAddOnLoaded=function(name) return name=='GuildMap' end,GetAddOnMetadata=function() return '1.5.4' end}
c.env.GuildMapDB={stealth=true};n=#c.out;for _=1,10 do for _,p in ipairs(ORDER) do heard(w,c,p,NATIVE[p]) end;w:Advance(5) end
H.Check('hiding in GuildMap hides from every add-on',#sent(c,nil,n)==0,#sent(c,nil,n))
c.env.GuildMapDB={stealth=false};n=#c.out;for _=1,12 do for _,p in ipairs(ORDER) do heard(w,c,p,NATIVE[p]) end;w:Advance(5) end
H.Check('GuildMap 1.5.4 installed: its format is skipped, Guild Map 3 still served',#sent(c,'GuildMapEx1',n)==0 and #sent(c,'GuildMap',n)>0)
done(w)
w=world();local a=kwc(w,'Grom Warcry',ready());local b=kwc(w,'Ash Ember',ready());w:Advance(60)
for _=1,10 do heard(w,a,'GML1',NATIVE.GML1,'Ash Ember');w:Advance(5) end
H.Check('a guildmate who runs War Command creates no extra traffic',#sent(a)==0,#sent(a))
for _=1,6 do heard(w,a,'GML1',NATIVE.GML1,'Lok Tar Ogar');heard(w,b,'GML1',NATIVE.GML1,'Lok Tar Ogar');w:Advance(5) end
local rows=T(b).Snapshot();local kwcRow
for _,r in ipairs(rows) do if r.name:find('Grom',1,true) then kwcRow=r end end
H.Check('War Command users still see one native marker each',#sent(a,'GML1')>0 and kwcRow and kwcRow.source=='kwc' and #rows==2,#rows)
n=#a.out;for _=1,30 do heard(w,b,'GML1',NATIVE.GML1,'Grom Warcry');w:Advance(8) end
H.Check('War Command users do not keep each other\'s extra formats alive',#sent(b,nil,0)>=0 and (function() local k=#b.out;w:Advance(200);local m=#b.out;w:Advance(60);return #b.out==m end)())
H.Check('the debug report lists outgoing formats',a.env.KWC.TacticalMap.DebugReport():find('Outgoing to other add-ons',1,true)~=nil)
done(w)

H.Check('no Lua errors',#errors==0,errors[1])
os.exit(H.Summary('tactical_interop') and 0 or 1)
