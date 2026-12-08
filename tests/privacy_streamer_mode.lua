-- Streamer mode is local display concealment only; stored and shared data stays intact.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Niez Darkoabs',rank=0,guid='Player-1-0000000A'})
local c=w:Client('Niez Darkoabs')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC
local P=K.Privacy
local db=c.env.KWCDB
local row={id='keep-row',name='Rival One',zone='Ashenvale',x=0.4,y=0.6}
db.guildPartitions['4242'].worldPvPKills={row}
db.worldPvPKills=db.guildPartitions['4242'].worldPvPKills
db.settings.tacticalMap={share=false,world=true}

H.Check('streamer mode is disabled by default',P and not P.Enabled() and db.settings.streamerMode==nil)
H.Check('disabled mode preserves display values',P.DisplayName('Rival One')=='Rival One' and P.DisplayLocation('Ashenvale')=='Ashenvale')
local ok,enabled=P.SetEnabled(true)
H.Check('mode can be enabled through the local privacy API',ok and enabled and P.Enabled())
local display=P.DisplayName('Rival One')
H.Check('player identity is replaced with a non-identifying local alias',display=='Player 1' and not display:find('Rival One',1,true))
H.Check('repeated identity uses the same session alias',P.DisplayName('RIVAL ONE')==display)
H.Check('location text is concealed locally',P.DisplayLocation('Ashenvale')=='Location hidden')
for i=1,511 do P.DisplayName('Observed Player '..i) end
H.Check('alias cache is bounded and overflow remains concealed',P.DisplayName('Beyond Alias Limit')=='Player')
H.Check('stored name, location and coordinates remain unchanged',db.worldPvPKills[1]==row and row.name=='Rival One' and row.zone=='Ashenvale' and row.x==0.4 and row.y==0.6)
H.Check('sharing preference and guild partition remain untouched',db.settings.tacticalMap.share==false and db.guildPartitionBound=='4242' and db.guildPartitions['4242'].worldPvPKills[1]==row)
local disabled,off=P.SetEnabled(false)
H.Check('mode can be disabled without changing underlying records',disabled and off==false and not P.Enabled() and row.name=='Rival One' and row.zone=='Ashenvale')
H.Check('disabled mode restores original display text',P.DisplayName('Rival One')=='Rival One' and P.DisplayLocation('Ashenvale')=='Ashenvale')
K.Schema.readOnly=true
local refused,reason=P.SetEnabled(true)
H.Check('new preference writes are refused in schema read-only mode',not refused and reason=='SavedVariables are read-only.' and not P.Enabled())
K.Schema.readOnly=false
H.Check('mode changes cause no runtime errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('privacy_streamer_mode') and 0 or 1)
