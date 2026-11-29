-- Mixed-version interoperability: the add-on under test beside an older released
-- build, both running their real files in one simulated guild.
-- usage: lua tests/mixed_release.lua <older KeepersWarCommand dir> [new dir]
local H=dofile('tests/harness/wow.lua')
local OLD=assert(arg[1],'older add-on folder required')
local NEW=arg[2] or 'KeepersWarCommand'
local w=H.World()
local newName,oldName,thirdName='Grom Warcry','Ash Ember','Brin Stone'
w:AddMember({name=newName,rank=1,guid='Player-1-0000000B'})
w:AddMember({name=oldName,rank=1,guid='Player-1-0000000A'})
w:AddMember({name=thirdName,rank=3,guid='Player-1-0000000C'})
local function boot(name,dir,hk,deaths)
 local c=w:Client(name);c.lifetimeHK=hk;c.mapID,c.mapX,c.mapY=1424,0.4,0.5
 local ids={[122]={60}}
 c.env.GetStatisticsCategoryList=function() return {122} end
 c.env.GetCategoryNumAchievements=function(category) return #(ids[category] or {}) end
 c.env.GetStatistic=function(category,index) return deaths,false,ids[category][index] end
 w:LoadAddon(c,dir);w:Login(c);return c
end
local new=boot(newName,NEW,111,'11')
local old=boot(oldName,OLD,222,'22')
w:Advance(30)
local N,O=new.env.KWC,old.env.KWC
H.Check('the two builds differ',N.version~=O.version,N.version..' vs '..O.version)
H.Check('both declare officer integration version 1',N.integrationVersion==1 and O.integrationVersion==1)
local both={{new,old,'new to old'},{old,new,'old to new'}}
local function byText(list,text) for _,e in ipairs(list or {}) do if tostring(e.text):find(text,1,true) then return e end end end

for i,p in ipairs(both) do
 local from,to,label=p[1],p[2],p[3]
 local F,T=from.env.KWC,to.env.KWC
 local tag='Ctazone'..i
 F.Operations.DetailedCTA(tag,'Hold the road',3,2,'HIGH','','');w:Advance(15)
 local cta=byText(to.env.KWCDB.ops,tag)
 H.Check(label..': Call to Arms arrives',cta~=nil)
 if cta then
  T.Operations.Respond(cta.id,'Coming');w:Advance(15)
  local seen=false;for _,s in pairs(from.env.KWCDB.responses[cta.id] or {}) do seen=seen or s=='Coming' end
  H.Check(label..': the response returns',seen)
  F.Operations.ChangeStatus('CTA',cta.id,'RESOLVED');w:Advance(15)
  H.Check(label..': resolution converges',byText(to.env.KWCDB.ops,tag).status=='RESOLVED',byText(to.env.KWCDB.ops,tag).status)
 end

 local target='Target Number'..i
 F.Operations.QuickBounty(target,'Camping','5g');w:Advance(15)
 local b=byText(to.env.KWCDB.bounties,target)
 H.Check(label..': bounty arrives',b~=nil)
 if b then
  T.Operations.AddSighting(b.id,'Westfall','by the farm');w:Advance(15)
  H.Check(label..': sighting returns',#(byText(from.env.KWCDB.bounties,target).sightings or {})==1)
  T.Operations.ClaimBounty(b.id);w:Advance(15)
  H.Check(label..': claim returns',next(byText(from.env.KWCDB.bounties,target).claims or {})~=nil)
  F.Operations.Delete('BOUNTY',b.id);w:Advance(20)
  local left=byText(to.env.KWCDB.bounties,target)
  H.Check(label..': authorised deletion converges',left==nil or left.deleted==true or left.status=='DELETED',left and left.status)
 end

 w:Advance(5)
 local title='Raid Night '..i
 F.RaidSignup.Create(title,'Friday 20:00 ST');w:Advance(15)
 local id
 for key,e in pairs(to.env.KWCDB.raidSignups and to.env.KWCDB.raidSignups.events or {}) do if e.title==title then id=key end end
 H.Check(label..': raid sign-up arrives',id~=nil)
 if id then
  T.RaidSignup.Respond(id,'Attending');w:Advance(15)
  local got=false;for _,r in pairs(F.RaidSignup.Responses(id)) do got=got or r.status=='Attending' end
  H.Check(label..': RSVP returns',got)
 end

 local listing=F.GuildLFG.Create({activity='Dungeon',name='Library '..i,minLevel=30,maxLevel=60,roles={Tank=true},needed=2,description='key',lifetimeMinutes=30})
 w:Advance(20)
 local found;for _,r in ipairs(T.GuildLFG.Browse()) do if r.name=='Library '..i then found=r end end
 H.Check(label..': Guild LFG listing arrives',listing and found~=nil)
 if found then
  T.GuildLFG.Interest(found.id,true);w:Advance(20)
  local mine;for _,r in ipairs(F.GuildLFG.Browse({mine=true})) do if r.name=='Library '..i then mine=r end end
  H.Check(label..': Guild LFG interest returns',mine and mine.interestedMembers and #mine.interestedMembers==1)
 end
end

-- Guild Services: a profession shared by one build is read by the other.
local function skills(c,id,name,rank)
 c.env.C_SkillInfo={GetNumSkillLines=function() return 1 end,GetSkillLineInfo=function() return {skillID=id,name=name,rank=rank} end}
 local S=c.env.KWC.GuildServices;S.SetSharing(true);S.Refresh(true)
end
skills(new,171,'Alchemy',143);w:Advance(30);skills(old,164,'Blacksmithing',201);w:Advance(60)
local function prof(c,who,name) local d=c.env.KWC.GuildServices.Context();local r=d and d.characters[who:lower()];return r and r.professions[name] end
H.Check('new to old: profession arrives',(prof(old,newName,'Alchemy') or {}).rank==143)
H.Check('old to new: profession arrives',(prof(new,oldName,'Blacksmithing') or {}).rank==201)

-- Native statistics.
N.PvP.RefreshMyStats();O.PvP.RefreshMyStats();w:Advance(40)
N.PvP.RequestGuildHonor(true);w:Advance(40)
local function hk(c,who) for _,r in pairs(c.env.KWCDB.pvp or {}) do if r.honor and r.honor.lifetime==who then return true end end;return false end
H.Check('lifetime honorable kills converge both ways',hk(old,111) and hk(new,222))
N.GuildRecords.SetSharing(true);O.GuildRecords.SetSharing(true)
N.GuildRecords.Sample();O.GuildRecords.Sample();w:Advance(30);N.GuildRecords.Sample();O.GuildRecords.Sample();w:Advance(60)
local function total(c,who) for _,r in ipairs(c.env.KWC.GuildRecords.DeathRankings('lifetime')) do if r.display==who or r.name==who:lower() then return r.value end end end
H.Check('native death totals converge both ways',total(old,newName)==11 and total(new,oldName)==22,tostring(total(old,newName))..' '..tostring(total(new,oldName)))

-- Late joiner on the old build recovers the board from the new build alone.
w:Advance(40)
N.Operations.DetailedCTA('Recoveryzone','Regroup',1,1,'HIGH','','');w:Advance(10)
w:Drop(old);w:Advance(5)
local late=boot(thirdName,OLD,5,'1');w:Advance(60);late.env.KWC.Sync.Request(true);w:Advance(60)
H.Check('an older build joining late recovers from the new build',byText(late.env.KWCDB.ops,'Recoveryzone')~=nil)

-- Map traffic: an older build without the map ignores it; one with the map
-- exchanges positions both ways.
N.TacticalMap.Set('share',true)
if late.env.KWC.TacticalMap then
 late.env.KWC.TacticalMap.Set('share',true);w:Advance(120)
 local function sees(c,who) for _,r in ipairs(c.env.KWC.TacticalMap.Snapshot()) do if r.sender:find(who,1,true) and r.source=='kwc' then return true end end;return false end
 H.Check('old to new: map position arrives',sees(new,thirdName))
 H.Check('new to old: map position arrives',sees(late,newName))
else
 w:Advance(120);H.Check('the older build ignores map traffic',true)
end
local _,_,_,drops=N.Net.Status()
H.Check('no messages were dropped',drops==0,drops)
H.Check('no Lua errors on either build',#new.errors==0 and #old.errors==0 and #late.errors==0,
 table.concat(new.errors,'|')..' / '..table.concat(old.errors,'|')..' / '..table.concat(late.errors,'|'))
os.exit(H.Summary('mixed_release') and 0 or 1)
