-- Weekly archive selector inside the existing leaderboard: lifetime stays the flagship; weeks are labelled partial.
local H=dofile('tests/harness/wow.lua')
local now=1799020800 -- Monday 2027-01-04 00:00 UTC
local current,previous,older='2027-W01','2026-W52','2026-W51'
local w=H.World({now=now,guildName='Keepers of Trogdor'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
local c=w:Client('Ash Ember');w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(3)
local K=c.env.KWC;K.V3.Shell.SetEnabled(false)
c.env.KWCDB.pvp={
 ['Ash Ember']={worldHK=40,weeklyWorld={[current]=2,[previous]=12,[older]=7},weeklyWorldAtByWeek={[current]=now,[previous]=now-604800,[older]=now-1209600}},
 ['Grom Warcry']={worldHK=30,weeklyWorld={[previous]=9,[older]=4},weeklyWorldAtByWeek={[previous]=now-604800,[older]=now-1209600}},
}
local W=K.WarRoom2;W.Show('leaderboards');w:Advance(1)
local page=W.pages.leaderboards
local function visible(part) for _,o in ipairs(c.allWidgets) do if o:IsVisible() and o.GetText then local s=o:GetText();if type(s)=='string' and s:find(part,1,true) then return true end end end end
local function click(label) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o:IsVisible() and o.text and o.text.GetText and o.text:GetText()==label and o.scripts.OnClick then o.scripts.OnClick(o);return true end end end
H.Check('the World PvP tab opens on the lifetime flagship with the selector shown',page.selector:IsShown() and page.boards.world:IsShown() and not page.boards.weekly:IsShown())
click('Weekly');w:Advance(0.5)
H.Check('Weekly switches to the weekly list, not the banner board',page.boards.weekly:IsShown() and not page.boards.world:IsShown())
H.Check('the current week is labelled partial',visible('THIS WEEK'))
click('<');w:Advance(0.5)
H.Check('stepping back selects an archived week labelled as partial retained data',visible('ARCHIVED') and visible('PARTIAL RETAINED DATA') and visible(previous))
H.Check('archived rows show their partial marker and counts',page.boards.weekly.data and #page.boards.weekly.data==2 and page.boards.weekly.data[1].weekly==true and page.boards.weekly.data[1].value==12)
click('Lifetime');w:Advance(0.5)
H.Check('Lifetime returns to the flagship banner board',page.boards.world:IsShown() and not page.boards.weekly:IsShown())
click('Battleground') ;click('Battlegrounds');w:Advance(0.5)
H.Check('the selector is hidden on other boards',not page.selector:IsShown())
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('leaderboard_weekly_selector') and 0 or 1)
