-- Per-character, per-guild unread state for the retained World PvP activity feed.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local function boot(name,saved)
 local c=w:Client(name,{saved=saved})
 w:LoadAddon(c,'KeepersWarCommand');w:Login(c)
 return c
end
local c=boot('Ash Ember')
local K=c.env.KWC;local A=K.GuildActivityState;local db=c.env.KWCDB
local initial=A.Unread()
H.Check('first run baselines retained history without presenting old events as unread',initial.available and initial.total==0)

db.worldPvPKills={
 {syncID='Player-1-0000000A:1-1:1',killer='Ash Ember',victim='Enemy One',count=1,zone='Ashenvale',epoch=w.now},
 {syncID='Player-1-0000000A:1-1:1',killer='Ash Ember',victim='Enemy One',count=1,zone='Ashenvale',epoch=w.now},
 {killer='Ash Ember',victim='Enemy Two',count=0,zone='Hillsbrad',at='2026-12-07 10:00'},
 {killer='Ash Ember',victim='Enemy Two',count=0,zone='Hillsbrad',at='2026-12-07 10:00'},
}
db.worldPvPDeaths={{syncID='Player-1-0000000A:1-2:1',victim='Ash Ember',killer='Unknown',zone='Ashenvale',epoch=w.now+1}}
local unread=A.Unread()
H.Check('new kill and death reports count by type including duplicate legacy rows',unread.available and unread.total==4 and unread.kills==3 and unread.deaths==1)
local sends=w.sentCount or 0
local marked,count=A.MarkRead()
H.Check('MarkRead records the current feed snapshot',marked and count==4 and A.Unread().total==0)
H.Check('read-state queries and mutations send no packets',(w.sentCount or 0)==sends)
table.insert(db.worldPvPKills,1,{syncID='Player-1-0000000A:1-3:1',killer='Ash Ember',victim='Enemy Three',count=1,zone='Arathi',epoch=w.now+2})
H.Check('a later event is unread after marking the earlier feed read',A.Unread().total==1 and A.Unread().kills==1)

db.guildPartitions['9001']={worldPvPKills={{syncID='old-guild-event',killer='Ash Ember',victim='Old Enemy',count=1,zone='Durotar',epoch=w.now}},worldPvPDeaths={}}
c.guildID=9001;w:Fire(c,'PLAYER_GUILD_UPDATE')
H.Check('first visit to another guild baselines only that guild feed',A.Unread().available and A.Unread().guild=='9001' and A.Unread().total==0)
H.Check('read cursors remain outside the synchronized guild partition',
 db.personalGuildActivityState~=nil and db.guildPartitions['4242'].personalGuildActivityState==nil
 and db.guildPartitions['9001'].personalGuildActivityState==nil)
table.insert(db.worldPvPKills,1,{syncID='guild-b-new',killer='Ash Ember',victim='New Enemy',count=1,zone='Durotar',epoch=w.now+3})
H.Check('new guild activity gets an independent unread cursor',A.Unread().total==1)
H.Check('guild activity read cursor stays scoped on the client',A.MarkRead())
c.guildID=4242;w:Fire(c,'PLAYER_GUILD_UPDATE')
H.Check('switching back restores the first guild unread count',A.Unread().guild=='4242' and A.Unread().total==1)
H.Check('marking one guild read does not change another guild cursor',A.MarkRead() and A.Unread().total==0)

local saved=w:Saved(c,{'KWCDB'});w:Drop(c)
c=boot('Ash Ember',saved);K=c.env.KWC;A=K.GuildActivityState;db=c.env.KWCDB
H.Check('read state survives reload for the same character and guild',A.Unread().available and A.Unread().guild=='4242' and A.Unread().total==0)
table.insert(db.worldPvPKills,1,{syncID='after-reload',killer='Ash Ember',victim='Enemy Four',count=1,zone='Arathi',epoch=w.now+4})
H.Check('post-reload activity remains unread until explicitly marked',A.Unread().total==1)
local altGUID='Player-1-0000000B'
w:AddMember({name='Ash Ember Alt',rank=3,guid=altGUID})
local alt=boot('Ash Ember Alt',saved)
local altUnread=alt.env.KWC.GuildActivityState.Unread()
H.Check('another character has its own read baseline',altUnread.available and altUnread.total==0)
table.insert(alt.env.KWCDB.worldPvPKills,1,{syncID='alt-only-event',killer='Ash Ember Alt',victim='Enemy Five',count=1,zone='Arathi',epoch=w.now+5})
H.Check('other-character activity state is isolated',alt.env.KWC.GuildActivityState.Unread().total==1
 and c.env.KWC.GuildActivityState.Unread().total==1
 and alt.env.KWCDB.personalGuildActivityState.characters[altGUID]~=nil
 and alt.env.KWCDB.personalGuildActivityState.characters['Player-1-0000000A']~=nil)

local errors={};for _,client in ipairs(w.clients) do for _,err in ipairs(client.errors) do errors[#errors+1]=err end end
H.Check('no client errors',#errors==0,table.concat(errors,' | '))
os.exit(H.Summary('guild_activity_state') and 0 or 1)
