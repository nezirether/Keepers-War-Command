-- Focused War Room Dispatch Board checks (off-client fixtures: layout and data logic only).
local H=dofile('tests/harness/wow.lua')
local w=H.World()
local names={'Ash Ember','Brann Iron','Cora Vale','Dun Rask','Eld Moth','Fenn Hale','Gale Wren','Holt Marr','Ivo Sable','Jun Kess','Kerr Dane','Lyra Voss','Mace Orr','Nyx Hale'}
for i,n in ipairs(names) do w:AddMember({name=n,rank=3,guid='Player-1-'..string.format('%08X',i)}) end
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local B=K.Dispatch;local Board,Data=B.Board,B.Data
local now=c.env.time()

-- Source: World PvP area snapshot only; native lifetime and weekly counters must not leak in.
local db=c.env.KWCDB;db.pvp=db.pvp or {}
local function seed(name,world,lifetime,at)
 db.pvp[name]={honorByArea=world and {world={value=world,at=at or now-60}} or nil,
  honor=lifetime and {available=true,lifetime=lifetime,lastRead=now-30} or nil}
end
seed('Ash Ember',120,99999)          -- lifetime must never be shown
seed('Brann Iron',0,500)             -- real zero is a zero, not missing
seed('Cora Vale',77,nil,now-3*86400) -- stale: last known
seed('Dun Rask',1234567,nil)
for i=5,12 do seed(names[i],i*3) end
-- Gale..: Mace Orr and Nyx Hale have no stats at all => Awaiting Stats rows
local rows=Data.Rows('all')
local by={}
for _,r in ipairs(rows) do by[r.name]=r end
H.Check('flagship metric is the world board',Data.metric=='world')
H.Check('native lifetime total is not used as the HK source',by['Ash Ember'].value==120)
H.Check('real zero displays 0 and is ranked',by['Brann Iron'].display.text=='0' and by['Brann Iron'].display.ranked==true)
H.Check('stale shows last known count with note',by['Cora Vale'].display.text=='77' and by['Cora Vale'].display.note=='Last known' and by['Cora Vale'].display.detail~=nil)
H.Check('missing stats show em dash, awaiting note, unranked, no position',by['Nyx Hale'].display.text==Data.dash and by['Nyx Hale'].display.note=='Awaiting stats' and by['Nyx Hale'].position==nil)
H.Check('rank numerals are sequential over ranked rows only',by['Dun Rask'].position==1)
H.Check('unvalued rows sort after valued rows',rows[#rows].value==nil and rows[#rows-1].value==nil)
local wk=Data.Display({value=40,status='Baseline unknown'},'weekly')
H.Check('weekly baseline unknown never ranks (dash) and keeps cached amount as detail',wk.text==Data.dash and wk.note=='Weekly baseline unknown' and wk.detail=='40')
H.Check('weekly partial labels the count',Data.Display({value=3,status='Partial'},'weekly').note=='Partial week')
H.Check('weekly flags are not applied to world rows',Data.Display({value=3,status='Partial'},'world').note==nil)

-- Mode resolution: both dimensions must fit; compact otherwise; no saved field.
H.Check('large viewport resolves normal',Board.ResolveMode(1200,800)=='normal')
H.Check('short viewport resolves compact even when wide',Board.ResolveMode(1920,700)=='compact')
H.Check('narrow viewport resolves compact',Board.ResolveMode(1000,900)=='compact')
local N,C=Board.Layout('normal'),Board.Layout('compact')
H.Check('normal geometry 1040x680 with 40px rows and rail',N.w==1040 and N.h==680 and N.railW==156 and B.Theme.geometry.row==40 and N.capacity==11 and N.inlineDossier==true)
H.Check('compact geometry 760x560 has no rail, on-demand dossier, fewer rows',C.w==760 and C.h==560 and C.railW==0 and C.inlineDossier==false and C.capacity==8 and C.detail==false)
H.Check('row capacity leaves the fixed footer clear',N.listTop+N.capacity*40+B.Theme.geometry.footer<=N.h and C.listTop+C.capacity*40+B.Theme.geometry.footer<=C.h)

-- Rendering: compact first, then normal.
Board.viewportOverride={900,640}
Board.Show()
local f=Board.Frame()
H.Check('compact board shown at 760x560 with menu button and no rail',f:IsShown() and f.width==760 and f.height==560 and f.menuBtn:IsShown() and not f.rail:IsShown())
local visible=0
for _,r in ipairs(Board.Rows()) do if r:IsShown() then visible=visible+1 end end
H.Check('compact page holds exactly the layout capacity',visible==8)
H.Check('page 2 exists for 14 rows',Board.last.pages==2)
Board.Select('Dun Rask')
H.Check('selection opens the on-demand dossier',f.dossier:IsShown() and Board.state.selected=='Dun Rask')
Board.SetPage(2)
H.Check('page change closes the dossier',not f.dossier:IsShown() and Board.state.selected==nil)
Board.SetPage(1);Board.Select('Dun Rask');Board.SetScope('online')
H.Check('scope change closes the dossier',not f.dossier:IsShown())
Board.SetScope('all')
H.Check('footer shows pager text',f.pageText.text=='Page 1 / 2' and f.count.text:find('14 keepers',1,true)~=nil)
Board.viewportOverride={1400,900};Board.Render()
H.Check('normal board resolves on next render',f.width==1040 and f.height==680 and f.rail:IsShown() and not f.menuBtn:IsShown())
visible=0;for _,r in ipairs(Board.Rows()) do if r:IsShown() then visible=visible+1 end end
H.Check('normal page holds 11 rows',visible==11)
local first=Board.Rows()[1]
H.Check('first row shows position 1 with gold medal edge and grouped readout',first.numeral.text=='1' and first.medal:IsShown() and first.cells[1].text=='7' and first.cells[1].shown~=false and first.entry.name=='Dun Rask')
H.Check('untranslated em dash row has no medal',not Board.Rows()[11].medal:IsShown() and Board.Rows()[4].medal:IsShown()==false)


-- Approved faction art: every piece exists as a power-of-two uncompressed 32-bit TGA at the manifest size.
local sizes={frame_top={256,16},frame_bottom={256,16},frame_left={16,256},frame_right={16,256},cap_tl={32,32},cap_tr={32,32},cap_br={32,32},cap_bl={32,32},standard_inset={64,64},nav_notch={16,16}}
local okAll=true
for _,fac in ipairs({'Horde','Alliance'}) do
 for _,piece in ipairs(B.Theme.artPieces) do
  local rel=B.Theme.ArtPath(fac,piece):gsub('^Interface\\AddOns\\',''):gsub('\\','/')
  local fh=io.open(rel,'rb')
  if not fh then okAll=false else
   local d=fh:read('*a');fh:close()
   local w,h=d:byte(13)+d:byte(14)*256,d:byte(15)+d:byte(16)*256
   if not (d:byte(3)==2 and d:byte(17)==32 and w==sizes[piece][1] and h==sizes[piece][2]) then okAll=false end
  end
 end
end
H.Check('all 20 faction TGA pieces resolve and match manifest size/format',okAll)
local art=f.artPieces
H.Check('art points at faction TGA files (no rotation/tiling calls)',art.frame_top.texture==B.Theme.ArtPath(K.Dispatch.faction,'frame_top') and art.cap_tl.texture~=nil)
B.Theme.art=false;Board.Render()
H.Check('art off falls back to matte bezel (pieces hidden, crest bar back)',not art.frame_top:IsShown() and f.crest:IsShown())
B.Theme.art=true;Board.Render()
H.Check('art on again hides the placeholder crest',art.frame_top:IsShown() and not f.crest:IsShown())

-- Ellipsis by measured width; faction palette; routing.
local fs=f.title
local out,cut=B.Theme.Fit(fs,'AVeryLongKeeperNameThatOverflows',60)
H.Check('long names ellipsize by measured width',cut and out:sub(-3)=='...' and fs:GetStringWidth()<=60)
H.Check('grouping inserts separators',B.Theme.Group(1234567)=='1,234,567' and B.Theme.Group(0)=='0')
local sawEvent={}
for frame in pairs(c.eventFrames) do for ev in pairs(frame.events) do sawEvent[ev]=true end end
H.Check('only supported events registered',sawEvent.PLAYER_GUILD_UPDATE and sawEvent.PLAYER_ENTERING_WORLD and not sawEvent.PLAYER_FACTION_CHANGED)
Board.Hide()
K.UI.Open('Leaderboards')
H.Check('K.UI.Open routes the leaderboard to the Dispatch Board',Board.IsShown())
K.UI.Toggle('Leaderboards')
H.Check('K.UI.Toggle closes it',not Board.IsShown())
local legacyCalled
K.UI.Open('Settings')
H.Check('other pages keep their existing handlers',not Board.IsShown() and #c.errors==0,tostring(c.errors[1]))
H.Check('no saved compact/override field',db.settings==nil or (db.settings.dispatchCompact==nil and db.settings.dispatchMode==nil))
H.Check('no client errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('dispatch_board') and 0 or 1)
