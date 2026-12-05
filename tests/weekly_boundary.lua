-- Weekly ranking key must follow the UTC Monday boundary, including across New Year.
local H=dofile('tests/harness/wow.lua')
local function weekAt(ts)
 local w=H.World({now=ts,guildName='Keepers of Trogdor'})
 w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
 local c=w:Client('Ash Ember');w:LoadAddon(c,'KeepersWarCommand');w:Login(c)
 return c.env.KWC.PvP.WeeklyInfo().week
end
-- fixed UTC epochs
local E={['2026-12-28 00:00:00']=1798416000,['2026-12-31 23:59:59']=1798761599,['2027-01-01 00:00:01']=1798761601,['2027-01-03 23:59:59']=1799020799,['2027-01-04 00:00:00']=1799020800,['2026-12-27 23:59:59']=1798415999}
H.Check('Monday 00:00 UTC starts the week',weekAt(E['2026-12-28 00:00:00'])~=weekAt(E['2026-12-27 23:59:59']))
H.Check('Thursday and Friday across New Year stay in one week',weekAt(E['2026-12-31 23:59:59'])==weekAt(E['2027-01-01 00:00:01']))
H.Check('Sunday 23:59:59 is still the same week',weekAt(E['2027-01-03 23:59:59'])==weekAt(E['2026-12-28 00:00:00']))
H.Check('next Monday starts a new week',weekAt(E['2027-01-04 00:00:00'])~=weekAt(E['2027-01-03 23:59:59']))
H.Check('keys keep the validated YYYY-Www shape',weekAt(E['2027-01-01 00:00:01']):match('^%d%d%d%d%-W%d%d$')~=nil)
os.exit(H.Summary('weekly_boundary') and 0 or 1)
