-- Shared redesign components and consistent page headers at minimum, default
-- and large window sizes.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(8)
local K=c.env.KWC;local P,W,S=K.WarRoomPages,K.WarRoom2,K.WarRoomSkin

-- Columns
local spec={{key='name',flex=2,min=120},{key='reward',width=60,drop=2},{key='zone',flex=1,min=80,drop=1},{key='seen',width=60,drop=3},{key='status',width=90}}
local function check(width,expect)
 local out=P.Columns(width,spec)
 local shown,right,ordered={},0,true
 for _,column in ipairs(spec) do
  local o=out[column.key]
  if o then shown[#shown+1]=column.key;if o.x<right-0.1 then ordered=false end;right=o.x+o.w end
 end
 H.Check(('columns at %d show %s without overlap or overflow'):format(width,expect),table.concat(shown,',')==expect and ordered and right<=width+0.1,table.concat(shown,',')..' right='..right)
end
check(700,'name,reward,zone,seen,status')
check(400,'name,reward,zone,status')
check(320,'name,zone,status')
check(230,'name,status')
check(150,'name,status')

-- Hero empty state
local host=c.env.CreateFrame('Frame',nil,c.env.UIParent)
local clicked=0
local hero=P.Hero(host,{art='heroCall',headline='No calls to arms yet',body='Rally guildmates for world PvP: organise a defence, launch an attack or form a group and get it done together.',action='Create a call to arms',onAction=function() clicked=clicked+1 end,secondary='How calls work'})
for _,size in ipairs({{900,600},{520,380},{340,260},{300,150},{180,300}}) do
 local width,height=size[1],size[2]
 hero:SetSize(width,height);hero:Fit(width,height)
 local fits=hero.action:IsShown() and hero.action:GetWidth()<=width and (hero.used<=height or hero.artSize==0)
 local _,_,_,_,y=hero.action:GetPoint()
 H.Check(('empty state at %dx%d keeps its action inside, art %d'):format(width,height,hero.artSize),fits and -y+hero.action:GetHeight()<=height+0.1 and (hero.artSize==0 or hero.artSize>=64) and hero.artSize<=176,('used %d y %d'):format(hero.used,-y))
end
hero.action.scripts.OnClick(hero.action)
H.Check('empty state action calls back once',clicked==1,clicked)
H.Check('hero art resolves to a shipped texture',(function() local path=S.AssetPath('heroCall');local f=path and io.open((path:gsub('^Interface\\AddOns\\',''):gsub('\\','/'))..'.tga','rb');if f then f:close();return true end;return false end)(),S.AssetPath('heroCall'))
for _,key in ipairs({'heroCall','heroRecords','heroGroup','heroTutorial','heroBounty','heroTrophy'}) do
 local path=S.AssetPath(key)
 local f=io.open((path:gsub('^Interface\\AddOns\\',''):gsub('\\','/'))..'.tga','rb')
 local head=f and f:read(18);if f then f:close() end
 H.Check(key..' is a 256px 32-bit TGA',head~=nil and head:byte(3)==2 and head:byte(17)==32 and head:byte(14)==1 and head:byte(16)==1)
end

-- Steps
local steps=P.Steps(host,{{icon='iconScroll',title='Post a call',text=string.rep('Create a short, clear call for world PvP. ',3)},{icon='iconGroup',title='Guildmates respond',text='Members mark their response.'},{icon='iconSword',title='Rally and resolve',text='Group up, carry out the plan and close the call.'}})
local wide,narrow=steps:FitHeight(520),steps:FitHeight(220)
local last,rows=0,true
for _,row in ipairs(steps.rows) do local _,_,_,_,y=row:GetPoint();if -y<last-0.1 then rows=false end;last=-y+row:GetHeight() end
H.Check('steps grow when narrow and rows never overlap',narrow>wide and rows and last<=narrow+0.1,wide..' '..narrow)

-- Headers
for _,case in ipairs({{900,560},{1180,760},{1600,960}}) do
 local width,height=case[1],case[2]
 W.Show('dashboard');w:Advance(0.5);W.Frame():SetSize(width,height);W.FitWindow()
 local problems={}
 for _,id in ipairs({'dashboard','cta','bounties','pvp','leaderboards','records','lfg','services','raids','alerts','settings'}) do
  W.Show(id);w:Advance(0.5);W.UpdateHeaderArtwork()
  local _,_,_,x=W.pageTitle:GetPoint()
  if W.headerCrest:IsShown() and x<14+W.headerCrest:GetWidth() then problems[#problems+1]=id..' title under crest' end
  if not W.headerCrest:IsShown() and x<24 then problems[#problems+1]=id..' title inset '..x end
  if id=='lfg' or id=='services' or id=='raids' then
   local _,_,_,tx=W.hallTabs:GetPoint()
   local last=W.hallTabs.segs[#W.hallTabs.segs]
   local _,_,_,lx=last:GetPoint()
   if tx~=x or tx+(lx or 0)+last:GetWidth()>width-212-52 then problems[#problems+1]=id..' tabs' end
   local banner
   for _,o in ipairs(c.allWidgets) do if o.kind=='Texture' and type(o.texture)=='string' and o.texture:find('FestiveTrogdor',1,true) and o:IsShown() then banner=o end end
   if banner and tx+(lx or 0)+last:GetWidth()>width-212-52-banner:GetWidth() then problems[#problems+1]=id..' tabs under seasonal banner' end
  end
 end
 H.Check(('headers and hall tabs are clear at %dx%d'):format(width,height),#problems==0 and #c.errors==0,table.concat(problems,'; ')..table.concat(c.errors,'|'))
end
os.exit(H.Summary('components') and 0 or 1)
