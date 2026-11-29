-- A failure in personal PvP tracking must never stop guild reporting.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Bo Pike',rank=3,guid='Player-1-0000000B'})
w.guidNames={['Player-2-0000E001']='Evil Rogue',['Player-2-0000E002']='Low Gnome'}
local a=w:Client('Ash Ember');w:LoadAddon(a,'KeepersWarCommand');w:Login(a)
local b=w:Client('Bo Pike');w:LoadAddon(b,'KeepersWarCommand');w:Login(b)
w:Advance(15);w:Pump()
local broken=0
a.env.KWC.PersonalPvP.Record=function() broken=broken+1;error('personal tracking is broken') end
local function reported(victim) for _,r in ipairs(b.env.KWCDB.worldPvPKills or {}) do if r.victim==victim then return true end end;return false end
w:Fire(a,'PARTY_KILL','Player-1-0000000A','Player-2-0000E002');w:Advance(6);w:Pump()
H.Check('a no-honor killing blow still reaches the guild',reported('Low Gnome'))
w:Advance(20)
w:Fire(a,'PARTY_KILL','Player-1-0000000A','Player-2-0000E001');a.sessionHK=(a.sessionHK or 0)+1
w:Fire(a,'PLAYER_PVP_KILLS_CHANGED','player');w:Advance(8);w:Pump()
H.Check('an honorable kill still reaches the guild',reported('Evil Rogue'))
H.Check('the failures are counted, not raised',broken>=2 and a.env.KWC.WorldPvPKills.PersonalRecordFailures()>=2 and #a.errors==0,broken..' '..tostring(a.errors[1]))
H.Check('the receiver has no errors',#b.errors==0,b.errors[1])
os.exit(H.Summary('personal_failure') and 0 or 1)
