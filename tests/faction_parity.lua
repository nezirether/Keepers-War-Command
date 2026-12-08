-- Horde and Alliance guilds: faction-relative labels and previews, and the unidentified-attacker
-- wire sentinel recognised in either faction's wording (it is never shown as a name).
local H=dofile('tests/harness/wow.lua')
local function client(faction)
 local w=H.World({guildName=faction=='Alliance' and 'Olympus' or 'Relentless'})
 w:AddMember({name='Mira Stormwind',rank=1,guid='Player-1-0000000B'})
 local c=w:Client('Mira Stormwind');c.faction=faction
 w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(6)
 return w,c
end
local function hasText(c,s)
 for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and type(o.text)=='string' and o.text:lower():find(s:lower(),1,true) then return true end end
 return false
end
for _,faction in ipairs({'Horde','Alliance'}) do
 local enemy=faction=='Horde' and 'Alliance' or 'Horde'
 local w,c=client(faction)
 local K=c.env.KWC
 K.WarRoom2.Show('cta');w:Advance(1)
 H.Check(faction..' CTA form: own faction present, other side seen',hasText(c,faction..' present') and hasText(c,enemy..' seen')
  and not hasText(c,enemy..' present') and not hasText(c,faction..' seen'))
 K.WorldPvPDeaths.Demo();w:Advance(1)
 H.Check(faction..' death preview names the opposing faction',hasText(c,enemy..' Rogue (preview)') and not hasText(c,faction..' Rogue (preview)'))
 local D=K.WorldPvPDeaths
 H.Check(faction..' unidentified sentinel recognised in both wordings',D.IsUnidentifiedAttacker('Unidentified Alliance attacker')
  and D.IsUnidentifiedAttacker('Unidentified Horde attacker') and D.IsUnidentifiedAttacker('Unknown Alliance attacker')
  and not D.IsUnidentifiedAttacker('Killed by: Rival') and not D.IsUnidentifiedAttacker('Varimathras'))
 H.Check(faction..' no Lua errors',#c.errors==0,tostring(c.errors[1]))
end
os.exit(H.Summary('faction_parity') and 0 or 1)
