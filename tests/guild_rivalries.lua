-- Guild Rivalries contract, event-time attribution, guild partitioning and views.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Thorn Iron',rank=3,guid='Player-1-0000000C'})
local function boot(name,guildID)
 local c=w:Client(name);c.guildID=guildID or 4242
 w:LoadAddon(c,'KeepersWarCommand');w:Login(c);return c
end
local grom,ash,thorn=boot('Grom Warcry'),boot('Ash Ember'),boot('Thorn Iron',9001)
w:Advance(1)
local function target(c,name,guild)
 c.target={name=name,guildName=guild,faction='Alliance'}
end
target(grom,'Enemy Rogue','Enemy Guild')
local GR=grom.env.KWC.Rivalries
H.Check('contract reports available for a bound guild',GR.Status().available==true)
H.Check('observed kill is recorded and queued once',GR.Record('K','Enemy Rogue','Hillsbrad Foothills',1))
w:Advance(12)
local localRows=GR.List('lifetime','')
local remote=grom.env.KWCDB.guildRivalries
local receiver=ash.env.KWC.Rivalries
local remoteDossier=receiver.Dossier('enemy guild','lifetime')
H.Check('guildmate receives the observed encounter',remoteDossier and remoteDossier.kills==1 and remoteDossier.deaths==0)
H.Check('other guild does not receive rival data',thorn.env.KWCDB.guildRivalries==nil)
H.Check('lifetime and weekly views include the encounter',#localRows==1 and localRows[1].kills==1 and GR.List('week','enemy')[1].kills==1)
H.Check('zero-death KD is nil and dossier reports observed member and zone',localRows[1].kd==nil and remoteDossier.members[1].name=='Enemy Rogue' and remoteDossier.zones[1].zone=='Hillsbrad Foothills')
H.Check('top guild hunter is the transport-supplied guildmate',remoteDossier.hunters[1].name=='Grom Warcry' and remoteDossier.hunters[1].kills==1)

local eventID=remote.receiptOrder[1]
local handler=grom.env.KWC.EventEvidence.handlers.RIVALRY
handler('KWC3','2;RIVALRY;K;Enemy Guild;Enemy Rogue;Hillsbrad Foothills;1;'..w.now,'GUILD','Grom Warcry',eventID)
H.Check('persistent receipt rejects the same event identity',GR.Dossier('enemy guild','lifetime').kills==1)

target(grom,'Enemy Rogue','Enemy Guild')
H.Check('confirmed death is recorded against the event-time guild',GR.Record('D','Enemy Rogue','Hillsbrad Foothills',1))
w:Advance(12)
local dossier=receiver.Dossier('enemy guild','lifetime')
H.Check('KD, member totals and contested-zone totals update',dossier.kills==1 and dossier.deaths==1 and dossier.kd==1 and dossier.members[1].deaths==1 and dossier.zones[1].count==2)

target(grom,'Unidentified Rogue',nil)
H.Check('unknown affiliation is retained separately',GR.Record('D','Unidentified Rogue','Arathi Highlands',1))
w:Advance(12)
local unknown=receiver.UnknownTotals('lifetime')
H.Check('unknown enemy is never assigned to a guild',unknown.kills==0 and unknown.deaths==1 and receiver.Dossier('enemy guild','lifetime').deaths==1,
 tostring(unknown.kills)..'/'..tostring(unknown.deaths)..' known='..tostring(receiver.Dossier('enemy guild','lifetime').deaths))

local updated,why=GR.SetPriority('enemy guild',true)
H.Check('verified officer can designate a priority rival',updated,why)
w:Advance(12)
H.Check('priority update synchronizes within the guild',receiver.List('lifetime','')[1].priority==true)
local denied,reason=receiver.SetPriority('enemy guild',false)
H.Check('non-officer cannot change rival priority',not denied and reason:find('officer',1,true)~=nil)

grom.instance='pvp'
local before=GR.UnknownTotals('lifetime').deaths
local blocked=GR.Record('D','Battleground Rogue','Alterac Valley',1)
H.Check('battleground reports are excluded',not blocked and GR.UnknownTotals('lifetime').deaths==before)
grom.instance=nil

grom.guildID=7777;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('guild switch hides the previous partition',#GR.List('lifetime','')==0)
grom.guildID=4242;w:Fire(grom,'PLAYER_GUILD_UPDATE')
H.Check('returning to a guild restores its rivalry history',GR.Dossier('enemy guild','lifetime').kills==1 and GR.Dossier('enemy guild','lifetime').deaths==1)

target(grom,'Rival Mage','Second Rival Guild')
H.Check('a second observed rival kill is recorded',GR.Record('K','Rival Mage','Arathi Highlands',1))
w:Advance(12)
local standings=GR.MemberStandings('lifetime')
H.Check('member standings aggregate only observed kills across rival guilds',#standings==1
 and standings[1].name=='Grom Warcry' and standings[1].kills==2 and standings[1].rivalGuilds==2
 and standings[1].rivals[1].kills==1 and standings[1].rivals[2].kills==1
 and standings[1].deaths==nil and standings[1].assists==nil)
H.Check('member standings sync to guildmates and remain private to the guild',
 receiver.MemberStandings('lifetime')[1].name=='Grom Warcry' and #thorn.env.KWC.Rivalries.MemberStandings('lifetime')==0)
H.Check('member standings can filter by rival and respect the row limit',
 #GR.MemberStandings('lifetime','Second Rival Guild',1)==1
 and #GR.MemberStandings('lifetime','No Such Rival')==0 and #GR.MemberStandings('lifetime','',0)==0)
local receiptsBefore=#grom.env.KWCDB.guildRivalries.receiptOrder
GR.MemberStandings('week');GR.MemberStandings('lifetime')
H.Check('standings queries do not mutate encounter receipts',#grom.env.KWCDB.guildRivalries.receiptOrder==receiptsBefore)
w:Rename('Grom Warcry','Grom Warcry Renewed');w:FireAll('GUILD_ROSTER_UPDATE');w:Advance(10)
standings=GR.MemberStandings('lifetime')
H.Check('verified roster rename retains standings under the current member name',#standings==1
 and standings[1].name=='Grom Warcry Renewed' and standings[1].kills==2)

local errors={};for _,c in ipairs(w.clients) do for _,e in ipairs(c.errors) do errors[#errors+1]=e end end
H.Check('no client errors',#errors==0,table.concat(errors,' | '))
os.exit(H.Summary('guild_rivalries') and 0 or 1)
