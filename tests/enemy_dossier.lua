local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Nez Dankdabs',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Guildmate',rank=3,guid='Player-1-0000000B'})
local c=w:Client('Nez Dankdabs')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(8)
local K=c.env.KWC
local guid='Player-9-0000AAAA'
local E=K.EnemyIdentity
E.Remember('Skarn','Orc','ROGUE',3,60,'Horde',guid)
local N=K.PersonalEnemyNotes
N.Set('Skarn','Tracks around Tarren Mill',guid)
c.env.KWCDB.worldPvPKills={
 {victim='Skarn',victimGUID=guid,count=2,zone='Hillsbrad',method='Honorable kill',at=300},
 {victim='Uncatalogued Rival',count=0,zone='Arathi',method='Killing blow (no honor)',at=100},
}
c.env.KWCDB.worldPvPDeaths={
 {victim='Guildmate',killer='Killed by: Skarn',killerGUID=guid,zone='Hillsbrad',method='Death recap: confirmed',evidence={confidence='confirmed'},epoch=400},
 {victim='Guildmate',killer='Suspected: Skarn',zone='Arathi',method='Death recap: suspected',evidence={confidence='suspected'},epoch=350},
 {victim='Guildmate',killer='Skarn',zone='Alterac foothills',method='Reported by victim',epoch=200},
}
c.env.KWCDB.bounties={{id='skarn-bounty',status='ACTIVE',details={target='Skarn',reward='25g'}}}
local sent=0;K.Net.Send=function() sent=sent+1;return true end
local D=K.EnemyDossier
local dossier=D.Get('Skarn')
H.Check('dossier combines native identity with verified GUID',dossier and dossier.identity.class=='ROGUE' and dossier.guid==guid and dossier.verified)
H.Check('dossier history includes recorded World PvP kills',dossier and dossier.history[1].kind=='guild-death' and dossier.history[3].kind=='kill')
H.Check('death recap confidence remains explicit',dossier and dossier.history[1].confidence=='confirmed' and dossier.history[2].confidence=='suspected')
H.Check('manual victim report remains distinct from confirmed recap evidence',dossier and dossier.history[4].confidence=='reported')
H.Check('GUID-only lookup resolves the canonical dossier',D.Get(nil,guid).name=='Skarn')
H.Check('bounty and private note references are included without rewriting them',dossier and #dossier.bounties==1 and dossier.bounties[1].id=='skarn-bounty' and dossier.note.note=='Tracks around Tarren Mill')
H.Check('search can find identity metadata fields',#D.Search('rogue')==1 and D.Search('rogue')[1].name=='Skarn')
H.Check('search returns name-only observed opponents without fabricating identity',D.Search('uncatalogued')[1].name=='Uncatalogued Rival' and not D.Search('uncatalogued')[1].verified)
H.Check('search honors its result cap',#D.Search('',1)<=1)
dossier.history[1].zone='edited copy'
H.Check('dossier results are copies and do not mutate stored history',c.env.KWCDB.worldPvPDeaths[1].zone=='Hillsbrad')
H.Check('dossier reads send no addon messages',sent==0)
H.Check('dossier does not infer or label assists',dossier.assists==nil)

print('enemy_dossier: done')
