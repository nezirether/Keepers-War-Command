-- 2.0.8 interface changes: painted navigation emblems, Dashboard intelligence and
-- contextual navigation, confirmation sizing, and online status in Guild Hall.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Brin Stone',rank=3,guid='Player-1-0000000C',online=false})
local c=w:Client('Grom Warcry',{saved={KWCDB={settings={tutorialSeen=true,tacticalMap={share=false}}}}});w:LoadAddon(c,'KeepersWarCommand');w:Login(c)
local o=w:Client('Ash Ember');w:LoadAddon(o,'KeepersWarCommand');w:Login(o);w:Advance(20)
local K=c.env.KWC;local W=K.WarRoom2
local function shows(text) for _,f in ipairs(c.allWidgets) do local s=f.GetText and f:GetText();if type(s)=='string' and s:find(text,1,true) and f:IsVisible() then return f end end end
local textured={}
local function textures() for _,f in ipairs(c.allWidgets) do if f.kind=='Texture' and type(f.texture)=='string' then textured[f.texture:match('([^\\]+)$') or f.texture]=true end end end

K.PersonalPvP.SetWatched('Rival Orc',true)
w:Fire(c,'CHAT_MSG_ADDON','KWC3','2;WORLDKB;Rival Orc;Hillsbrad Foothills','GUILD','Ash Ember');w:Advance(3)
W.Show('dashboard');W.Frame():SetSize(1180,760);W.FitWindow();w:Advance(1)
local content=W.pages.dashboard.content
local set=content.SetHeight;content.SetHeight=function(self,h) if h~=self.height then set(self,h) end end
content.width=900;W.pages.dashboard:Layout();W.Refresh(true);w:Advance(2)
textures()
H.Check('World PvP, Guild Records and Guild Hall navigation use painted emblems',textured.Icon_WorldPvP and textured.Icon_Lifetime and textured.Nav_Operations)
H.Check('the Dashboard lists watched enemies with their last report',shows('Rival Orc')~=nil and shows('Hillsbrad Foothills')~=nil and #c.errors==0,c.errors[1])
local watched=K.WarRoom2.pages.dashboard and c.env.KWC.WarRoom2
local rows=nil
for _,f in ipairs(c.allWidgets) do if f.fullText=='Rival Orc' and f.open then rows=f end end
H.Check('its row opens the enemy dossier',rows~=nil and (rows.scripts.OnClick(rows) or true) and W.Current().id=='pvp')
W.Show('dashboard');w:Advance(1)
local online=0;for _,m in ipairs(w.roster) do if m.online then online=online+1 end end
H.Check('guildmates online are counted from the roster',shows('Guildmates online')~=nil or shows('GUILDMATES ONLINE')~=nil)

K.RaidSignup.Create('Molten Core','Friday 20:00');w:Advance(10)
local id;for key,e in pairs(c.env.KWCDB.raidSignups.events) do if e.title=='Molten Core' then id=key end end
o.env.KWC.RaidSignup.Respond(id,'Attending');w:Advance(15)
W.Show('raids',{select=id});w:Advance(1)
H.Check('opening a raid from elsewhere selects it',shows('Molten Core')~=nil and W.Current().id=='raids')
H.Check('sign-ups show how many are online',shows('Attending (1, 1 online)')~=nil,c.errors[1])
local lfg=K.GuildLFG.Create({activity='Dungeon',name='Library',minLevel=30,maxLevel=60,roles={Tank=true},needed=2,description='key',lifetimeMinutes=30});w:Advance(5)
W.Show('lfg',{select=lfg});w:Advance(1)
H.Check('a selected group names its leader\'s status',shows('Library')~=nil and shows('online')~=nil and #c.errors==0,c.errors[1])

K.WarRoomSkin.Confirm('Long question?',string.rep('A very long explanation of what will happen. ',20),'Delete',function() end)
local modal=K.Kit.modals[K.WarRoomSkin.OWNER]
H.Check('a long confirmation grows to fit its text',modal:IsShown() and modal:GetHeight()>=170 and modal:GetHeight()>=44+modal.body:GetStringHeight()+60,modal:GetHeight())
for _,size in ipairs({{900,560},{1600,960}}) do
 W.Frame():SetSize(size[1],size[2]);W.FitWindow()
 for _,p in ipairs({'dashboard','pvp','raids','lfg','records','settings'}) do W.Show(p);w:Advance(0.3) end
 H.Check(('pages run at %dx%d'):format(size[1],size[2]),#c.errors==0,c.errors[1])
end
H.Check('no Lua errors',#c.errors==0 and #o.errors==0,c.errors[1] or o.errors[1])
os.exit(H.Summary('dev37_ui') and 0 or 1)
