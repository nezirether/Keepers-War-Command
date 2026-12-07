-- Guild World PvP history is isolated without losing legacy or personal data.
local H=dofile('tests/harness/wow.lua')
local w=H.World({guildID=4242})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local saved={KWCDB={schemaVersion=2,migrations={rootSchema=1,factionBoardStore=1},
 guildPartitionInitialized=true,guildPartitionBound='4242',
 guildPartitions={
  ['4242']={worldPvPKills={{victim='Guild A Enemy',count=1}},worldPvPDeaths={{victim='Ash Ember',killer='Killed by: Guild A Enemy'}}},
  ['9002']={worldPvPKills={{victim='Guild B Enemy',count=1}},worldPvPDeaths={{victim='Ash Ember',killer='Killed by: Guild B Enemy'}}},
 },
 worldPvPKills={{victim='Legacy unscoped enemy',count=1}},
 worldPvPDeaths={{victim='Ash Ember',killer='Killed by: Legacy unscoped enemy'}},
 personalPvPCareer={['Player-1-0000000A']={honor=9,deaths=2,enemies={}}}}}
local c=w:Client('Ash Ember',{saved=saved})
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(2)
local K=c.env.KWC;local db=c.env.KWCDB
local career=db.personalPvPCareer
H.Check('current guild loads its partitioned World PvP feed',#db.worldPvPKills==1 and db.worldPvPKills[1].victim=='Guild A Enemy' and db.worldPvPDeaths[1].killer=='Killed by: Guild A Enemy')
H.Check('unscoped pre-partition history is preserved but not adopted by this guild',db.worldPvPKills[1].victim~='Legacy unscoped enemy' and db.unscopedGuildArchive.worldPvPHistoryBeforeGuildScope[1].worldPvPKills[1].victim=='Legacy unscoped enemy' and db.unscopedGuildArchive.worldPvPHistoryBeforeGuildScope[1].worldPvPDeaths[1].victim=='Ash Ember')
H.Check('history partition migration is versioned',db.guildPvPHistoryPartitionVersion==1)

db.worldPvPKills[#db.worldPvPKills+1]={victim='New Guild A Enemy',count=1}
db.worldPvPDeaths[#db.worldPvPDeaths+1]={victim='Ash Ember',killer='Killed by: New Guild A Enemy'}
c.guildID=9002;K.RefreshGuildScope()
H.Check('switching guilds loads only the other guild feed',#db.worldPvPKills==1 and db.worldPvPKills[1].victim=='Guild B Enemy' and db.worldPvPDeaths[1].killer=='Killed by: Guild B Enemy')
db.worldPvPKills[#db.worldPvPKills+1]={victim='New Guild B Enemy',count=1}
c.guildID=4242;K.RefreshGuildScope()
local names={};for _,r in ipairs(db.worldPvPKills) do names[r.victim]=true end
H.Check('returning to a guild restores its full feed without the other guild',names['Guild A Enemy'] and names['New Guild A Enemy'] and not names['Guild B Enemy'] and not names['New Guild B Enemy'])
H.Check('personal combat career remains outside guild feed partitions',db.personalPvPCareer==career and db.personalPvPCareer['Player-1-0000000A'].honor==9)
H.Check('both guild histories remain stored in their own partitions',db.guildPartitions['4242'].worldPvPKills[2].victim=='New Guild A Enemy' and db.guildPartitions['9002'].worldPvPKills[2].victim=='New Guild B Enemy')
c.inGuild=false;K.RefreshGuildScope()
db.worldPvPKills={{victim='Unguilded Local Event',count=1}}
c.inGuild=true;c.guildID=9002;K.RefreshGuildScope()
local bNames={};for _,r in ipairs(db.worldPvPKills) do bNames[r.victim]=true end
H.Check('unguilded local history is archived instead of adopted by the next guild',bNames['Guild B Enemy'] and not bNames['Unguilded Local Event'] and db.unscopedGuildArchive.worldPvPHistoryBeforeGuildScope[2].worldPvPKills[1].victim=='Unguilded Local Event')
H.Check('guild rebind produces no Lua errors',#c.errors==0,tostring(c.errors[1]))

print('world_pvp_guild_partition: done')
