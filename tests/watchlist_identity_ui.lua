-- Watchlist and enemy dossier follow a verified enemy rename; privacy stays local to the character.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Iron Pact'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember');c.guildID=4242
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(4)
local K=c.env.KWC;K.V3.Shell.SetEnabled(false)
local W=K.WarRoom2;local P=K.PersonalPvP;local E=K.EnemyIdentity;local N=K.PersonalEnemyNotes
local guid='Player-9-0000AAAA';local name='Old Rival'
c.env.GetPlayerInfoByGUID=function(g) if g==guid then return 'Rogue','ROGUE','Orc','Orc',3,name end end
local sent=0;local send=K.Net.Send;K.Net.Send=function() sent=sent+1;return true end
K.EnemyIdentity.RememberGUID(guid,{broadcast=false})
P.SetWatched('Old Rival',true)
N.Set('Old Rival','opens with a stealth stun',guid)
name='New Rival';E.RememberGUID(guid,{broadcast=false});w:Advance(1)
W.Show('pvp');w:Advance(1)
local page=W.Page and W.Page('pvp')
local function visible(part) for _,o in ipairs(c.allWidgets) do if o:IsVisible() and o.GetText then local s=o:GetText();if type(s)=='string' and s:find(part,1,true) then return true end end end end
local function click(label) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o:IsVisible() and o.text and o.text.GetText and o.text:GetText()==label and o.scripts.OnClick then o.scripts.OnClick(o);return true end end end
H.Check('the renamed enemy is still watched under its verified name',P.IsWatched('New Rival') and P.IsWatched('Old Rival') and #P.Watchlist()==1 and P.Watchlist()[1].name=='New Rival')
H.Check('the private note follows the verified enemy to the new name',N.Get('New Rival',guid) and N.Get('New Rival',guid).note=='opens with a stealth stun')
click('Watchlist');w:Advance(0.5)
H.Check('the Watchlist tab shows the current verified name, not the old one',visible('New Rival') and not visible('Old Rival'))
H.Check('unwatching from the interface removes the enemy under every alias',P.SetWatched('New Rival',false) and #P.Watchlist()==0 and not P.IsWatched('Old Rival'))
H.Check('watch data stays in this character only and sends nothing',sent==0 and K.Identity.Book(false).watchlist==nil)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('watchlist_identity_ui') and 0 or 1)
