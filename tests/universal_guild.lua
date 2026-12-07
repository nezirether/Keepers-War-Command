-- Universal guild support (simulated client; native evidence is separate): the War Room shows the
-- player's actual guild for any guild or faction, handles an unguilded player and a guild switch,
-- and the public UI source carries no baked-in guild name outside the optional guild-art files.
local H=dofile('tests/harness/wow.lua')

local function boot(guild,faction)
 local w=H.World({guildName=guild})
 local viewer='Test Player'
 w:AddMember({name=viewer,rank=1,guid='Player-1-0000000B'})
 w:AddMember({name='Other Member',rank=3,guid='Player-1-0000000C'})
 local c=w:Client(viewer)
 c.faction=faction
 w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(6)
 c.env.KWC.V3.Shell.SetEnabled(false)
 return w,c,c.env.KWC
end

local function heroNote(K)
 local W=K.WarRoom2
 W.Show('leaderboards');W.pages.leaderboards:Update()
 return W.pages.leaderboards.hero.note:GetText() or '',W.pages.leaderboards.hero.title:GetText() or ''
end

local w,c,K=boot('Iron Pact','Alliance')
local note,title=heroNote(K)
H.Check('Alliance guild: leaderboard names the actual guild',note:find('Iron Pact',1,true)~=nil and not note:find('Trogdor',1,true))
H.Check('Alliance guild: title is the generic board name',title=='World PvP Leaderboard')

w,c,K=boot('Dusk Raiders','Horde')
note=heroNote(K)
H.Check('Horde guild: leaderboard names the actual guild',note:find('Dusk Raiders',1,true)~=nil)

-- Guild switch: the label follows the live guild.
w.guildName='Moon Wardens'
w:Fire(c,'PLAYER_GUILD_UPDATE','player');w:Advance(2)
note=heroNote(K)
H.Check('guild switch: leaderboard follows the new guild',note:find('Moon Wardens',1,true)~=nil and not note:find('Dusk Raiders',1,true))

-- Unguilded player.
c.env.GetGuildInfo=function() return nil end
c.env.IsInGuild=function() return false end
local ok,err=pcall(function() note=heroNote(K) end)
H.Check('unguilded player: page renders without errors and without a guild name',ok and note:find('Moon Wardens',1,true)==nil,err)

-- Source lint: the public default UI never hardcodes a guild name.
local allowed={['KeepersWarCommand.toc']=true,['UI/ThemeArt.lua']=true,['UI/CuratedThemes.lua']=true,['UI/Design/Tokens.lua']=true,['UI/Design/Brand.lua']=true,['UI/V3/Settings.lua']=true,['UI/V3/Hook.lua']=true,['UI/V3/Shell.lua']=true}
local bad={}
local p=io.popen('git ls-files "KeepersWarCommand/UI/*.lua" "KeepersWarCommand/Engine/*.lua" "KeepersWarCommand/KeepersWarCommand.toc"')
for path in p:lines() do
 local rel=path:gsub('^KeepersWarCommand/','')
 if not rel:find('^UI/Dispatch/') and not allowed[rel] then
  local f=io.open(path,'rb')
  if f then
   local text=f:read('*a');f:close()
   if text:find('Keepers of Trogdor',1,true) or text:find('KEEPERS OF TROGDOR',1,true) or text:find('WARLORD OF TROGDOR',1,true) then bad[#bad+1]=rel end
  end
 end
end
p:close()
H.Check('no baked-in guild name in public default UI, engine or TOC',#bad==0,table.concat(bad,', '))
print('universal_guild: done')
local toc=assert(io.open('KeepersWarCommand/KeepersWarCommand.toc','rb')):read('*a')
local title=toc:match('## Title:([^\r\n]*)') or '';local notes=toc:match('## Notes:([^\r\n]*)') or ''
H.Check('TOC title and notes are guild-neutral (Author credit is attribution only)',not (title..notes):find('Trogdor',1,true) and title:find('Keepers War Command',1,true)~=nil)
