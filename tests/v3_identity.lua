-- Local player identity for the 3.0 leaderboard: supported APIs only, honest unknowns.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local D=K.V3.Data;local e=c.env
e.UnitRace=function() return 'Blood Elf','BloodElf' end;e.UnitSex=function() return 3 end;e.UnitPVPRank=function() return 9 end
local id=D.LocalIdentity()
H.Check('race token, sex and rank come from the client APIs',id.race=='BloodElf' and id.sex==3 and id.rank==5)
e.UnitPVPRank=function() return 0 end
H.Check('no honour rank stays unknown instead of rank 0',D.LocalIdentity().rank==nil)
e.UnitRace=function() return nil end;e.UnitSex=function() return 1 end;e.UnitPVPRank=nil
id=D.LocalIdentity()
H.Check('missing or unsupported values stay nil',id.race==nil and id.sex==nil and id.rank==nil)
e.UnitRace=function() error('boom') end
H.Check('an API error is contained',pcall(D.LocalIdentity)==true)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_identity') and 0 or 1)
