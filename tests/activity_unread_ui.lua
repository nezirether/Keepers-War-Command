-- Dashboard World PvP activity card: compact unread link + explicit Mark read.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=5,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(5)
local K=c.env.KWC;local W=K.WarRoom2
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function link(prefix) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and type(o.text)=='table' and o.text.GetText and (o.text:GetText() or ''):find(prefix,1,true)==1 and visible(o) then return o end end end
local unread,marked=0,0
K.GuildActivityState={Unread=function() return {available=true,total=unread} end,MarkRead=function() marked=marked+1;unread=0;return true,0 end}
W.Show('dashboard');W.Frame():SetSize(1180,760);W.FitWindow();w:Advance(1)
local card=W.pages.dashboard.activity
H.Check('no unread: no link and no indicator',not link('Mark read'))
unread=3;card:RefreshUnread()
local b=link('Mark read')
H.Check('unread reports show one compact link with the count',b and b.text:GetText()=='Mark read (3)')
b.scripts.OnClick(b);w:Advance(0.2)
H.Check('Mark read goes through the local state API and clears the link',marked==1 and not link('Mark read'))
unread=250;card:RefreshUnread()
H.Check('large counts stay compact',link('Mark read').text:GetText()=='Mark read (99+)')
K.GuildActivityState={Unread=function() return {available=false,total=9} end}
card:RefreshUnread()
H.Check('unavailable guild scope hides the indicator',not link('Mark read'))
K.GuildActivityState=nil;card:RefreshUnread()
H.Check('missing engine is harmless',not link('Mark read') and #c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('activity_unread_ui') and 0 or 1)
