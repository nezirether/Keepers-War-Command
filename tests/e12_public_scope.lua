-- E12: retired modules stay outside the active runtime while historical guild
-- partitions and the public/shared PvP and guild surfaces remain intact.
local H=dofile('tests/harness/wow.lua')
local history={events={['raid-1']={id='raid-1'}},responses={['raid-1']={['ash ember']={status='Attending'}}}}
local spoils={['raid-1']={items={{item=1}}}}
local commands={templates={{text='hold'}}}
local lfg={listings={['lfg-1']={id='lfg-1',name='historical'}}}
local saved={guildPartitionInitialized=true,guildPartitionBound='4242',guildPartitions={['4242']={raidSignups=history,warSpoils=spoils,raidCommand=commands,guildLFG=lfg}}}
local w=H.World({guildID=4242});w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember',{saved={KWCDB=saved}})
w:LoadAddon(c,'KeepersWarCommand');c.guildID=4242;w:Login(c);w:Fire(c,'INITIAL_CLUBS_LOADED');w:Advance(5)
local K=c.env.KWC;local db=c.env.KWCDB
H.Check('retired scheduling, spoils, LFG and Raid Tools engines are absent',K.RaidTools==nil and K.RaidSignup==nil and K.RaidCommand==nil and K.WarSpoils==nil and K.GuildLFG==nil)
H.Check('all historical raid and LFG values survive guild binding',db.raidSignups and db.raidSignups.events['raid-1'] and db.warSpoils and db.warSpoils['raid-1'] and db.raidCommandTemplates and db.guildLFG and db.guildLFG.listings['lfg-1'])
H.Check('historical values remain in the original guild partition',db.guildPartitions['4242'].raidSignups==db.raidSignups and db.guildPartitions['4242'].warSpoils==db.warSpoils and db.guildPartitions['4242'].raidCommandTemplates==db.raidCommandTemplates and db.guildPartitions['4242'].raidCommand==db.raidCommand and db.guildPartitions['4242'].guildLFG==db.guildLFG,table.concat({tostring(db.guildPartitions['4242'].raidSignups==db.raidSignups),tostring(db.guildPartitions['4242'].warSpoils==db.warSpoils),tostring(db.guildPartitions['4242'].raidCommand==db.raidCommand),tostring(db.guildPartitions['4242'].raidCommandTemplates==db.raidCommandTemplates),tostring(db.guildPartitions['4242'].guildLFG==db.guildLFG)},','))
H.Check('PvP, operations, identity and guild services remain active',K.PvP and K.Operations and K.GuildServices and K.GuildRecords and K.Identity)
local archivedListings=db.guildLFG.listings
w:Fire(c,'CHAT_MSG_ADDON','KWL1','L|legacy-peer','GUILD','Old LFG Peer')
H.Check('old KWL1 peers are ignored before delivery',c.prefixes.KWL1==nil and db.guildLFG.listings==archivedListings and #c.errors==0)
H.Check('no load-time errors',#c.errors==0,table.concat(c.errors,' | '))
os.exit(H.Summary('e12_public_scope') and 0 or 1)
