-- Watched-enemy detection through the shared sighting scanner: exact matches,
-- cooldown, instance and loading suppression, and the shared alert switch.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry')
local seen
c.env.UnitExists=function(unit) return unit=='target' and seen~=nil end
c.env.UnitIsPlayer=function(unit) return unit=='target' and seen~=nil end
c.env.UnitIsUnit=function() return false end
c.env.UnitCanAttack=function() return seen~=nil and seen.hostile end
local name=c.env.UnitName
c.env.UnitName=function(unit) if unit=='target' then if seen then return seen.name end return nil end return name(unit) end
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(10)
local K=c.env.KWC
local frame=K.Toast.channels.bountyAlert.frame
local function look(who,hostile)
 frame:Hide();frame.kicker:SetText('')
 seen={name=who,hostile=hostile~=false};w:Fire(c,'PLAYER_TARGET_CHANGED');w:Advance(0.2)
 local hit=frame:IsShown() and (frame.kicker:GetText() or ''):find('WATCHED ENEMY',1,true)~=nil
 seen=nil;return hit
end
local function later() w:Advance(120) end
H.Check('nothing alerts with an empty watchlist',not look('Rival Orc'))
H.Check('an enemy can be added to the watchlist',K.PersonalPvP.SetWatched('Rival Orc',true) and K.PersonalPvP.IsWatched('rival orc'))
later();H.Check('a watched enemy alerts when targeted',look('Rival Orc'))
w:Advance(30);H.Check('and not again within the cooldown',not look('Rival Orc'))
later();H.Check('a partial name never matches',not look('Rival'))
later();H.Check('a friendly player never alerts',not look('Rival Orc',false))
for _,kind in ipairs({'party','raid','pvp','arena','scenario'}) do
 later();c.instance=kind;w:Fire(c,'PLAYER_ENTERING_WORLD',false,false);w:Advance(2)
 H.Check('suppressed in instance type '..kind,not look('Rival Orc'))
 c.instance=nil;w:Fire(c,'PLAYER_ENTERING_WORLD',false,false);w:Advance(20)
end
later();w:Fire(c,'PLAYER_LEAVING_WORLD');H.Check('suppressed during a loading screen',not look('Rival Orc'))
 w:Fire(c,'PLAYER_ENTERING_WORLD',false,false);w:Advance(20)
later();H.Check('alerts resume outdoors',look('Rival Orc'))
c.env.KWCDB.settings.bountyAlerts=false;later();H.Check('the alert switch turns watchlist alerts off',not look('Rival Orc'))
c.env.KWCDB.settings.bountyAlerts=true
K.PersonalPvP.SetWatched('Rival Orc',false);later();H.Check('a removed enemy no longer alerts',not look('Rival Orc'))
c.instance='raid';w:Fire(c,'PLAYER_ENTERING_WORLD',false,false);w:Advance(2)
frame:Hide();K.BountyAlerts.Demo();H.Check('manual previews remain available in an instance',frame:IsShown())
H.Check('no Lua errors',#c.errors==0,table.concat(c.errors,'|'))
os.exit(H.Summary('watchlist') and 0 or 1)
