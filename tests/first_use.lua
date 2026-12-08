-- First-use walkthrough (simulated client): fresh install and returning-user upgrade.
-- Plug and play: guild and faction are detected, no tutorial or unlocked frames forced, every main page
-- renders its empty state, a discoverable entry point exists, and nothing intrusive is switched on.
local H=dofile('tests/harness/wow.lua')

local function boot(faction,guild,saved)
 local w=H.World({guildName=guild})
 w:AddMember({name='New Player',rank=3,guid='Player-1-0000000A'})
 w:AddMember({name='Guild Friend',rank=3,guid='Player-1-0000000B'})
 local c=w:Client('New Player',saved and {saved=saved} or nil)
 c.faction=faction
 w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(6)
 return w,c,c.env.KWC
end

-- Fresh install, Alliance guild.
local w,c,K=boot('Alliance','Stormward Company')
H.Check('fresh install: War Room is the 2.0 presentation by default',K.V3.Shell.Enabled()==false)
H.Check('fresh install: no tutorial is forced open',not (K.Tutorial and K.Tutorial.IsActive and K.Tutorial.IsActive()))
H.Check('fresh install: a discoverable entry point exists (minimap button)',K.Minimap~=nil)
local discovery=0
for _,line in ipairs(c.printed) do if line:find('Click the minimap button to open the War Room',1,true) then discovery=discovery+1 end end
H.Check('fresh install: one-time minimap discovery guidance appears without opening a wizard',discovery==1 and not c.env.KWCDB.settings.tutorialFresh)
local W=K.WarRoom2
local ok=true
for _,page in ipairs({'dashboard','leaderboards','bounties','pvp','cta','records','alerts','settings'}) do
 local good=pcall(function() W.Show(page);if W.pages[page] and W.pages[page].Update then W.pages[page]:Update() end end)
 ok=ok and good and W.Current().id==page
end
H.Check('fresh install: every main page opens and renders its empty state',ok)
H.Check('fresh install: no Lua errors',#c.errors==0,tostring(c.errors[1]))
local settings=c.env.KWCDB.settings
H.Check('fresh install: intrusive options are not forced on (alert frames locked, tutorial not marked running)',settings.tutorialFresh==nil or settings.tutorialFresh==false)

-- Rank fixture shows every rank for the player's faction without touching stored data.
local lb=W.pages.leaderboards
local before=c.env.KWCDB.pvp
lb.Fixture('Alliance');W.Show('leaderboards');lb:Update()
local shown=0;for _,row in ipairs(lb.boards.world.rows) do if row:IsShown() then shown=shown+1 end end
H.Check('rank fixture lists ranks 14 down to 0 plus an unknown (16 demo rows)',lb.boards.world.data and #lb.boards.world.data==16,tostring(lb.boards.world.data and #lb.boards.world.data))
lb.Fixture(nil)
H.Check('rank fixture is isolated: stored data untouched and live board restored',c.env.KWCDB.pvp==before and not lb.boards.world.data[1].fixture)

-- Returning user: settings and data survive; the old stored shell flag does not force the hybrid shell.
local saved={KWCDB={settings={tutorialSeen=true,ui3=true,pvpKillAlerts=false,tacticalMap={share=false}},
 bounties={{id='keep-1',text='Rival @ Ashenvale',details={target='Rival'},status='ACTIVE',author='Guild Friend',created=1700000000}}}}
local w2,c2,K2=boot('Horde','Iron Pact',saved)
H.Check('returning user: existing alert preference is preserved',c2.env.KWCDB.settings.pvpKillAlerts==false)
local returningDiscovery=0
for _,line in ipairs(c2.printed) do if line:find('Click the minimap button to open the War Room',1,true) then returningDiscovery=returningDiscovery+1 end end
H.Check('returning user: fresh-install discovery guidance is not repeated',returningDiscovery==0)
local function hasBounty(db)
 for _,e in ipairs(db.bounties or {}) do if e.id=='keep-1' then return true end end
 for _,e in ipairs((db.unscopedGuildArchive or {}).bounties or {}) do if e.id=='keep-1' then return true end end -- legacy unscoped data is archived, never adopted into a guild
 for _,part in pairs(db.guildPartitions or {}) do for _,e in ipairs(part.bounties or {}) do if e.id=='keep-1' then return true end end end
end
H.Check('returning user: historical bounty data is preserved (active table, guild partition or the legacy archive)',hasBounty(c2.env.KWCDB))
H.Check('returning user: stale shell flag does not force the 3.0 shell',K2.V3.Shell.Enabled()==false)
H.Check('returning user: no tutorial for a user who has seen it',not (K2.Tutorial and K2.Tutorial.IsActive and K2.Tutorial.IsActive()))
H.Check('returning user: no Lua errors',#c2.errors==0,tostring(c2.errors[1]))
print('first_use: done')
