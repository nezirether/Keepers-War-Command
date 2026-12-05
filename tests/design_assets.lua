-- Static checks for the design framework: shipped art exists, TOC wiring, scope.
local H=dofile('tests/harness/wow.lua')
local w=H.World();w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember');w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local D=c.env.KWC.Design
local function exists(path) local f=io.open(path,'rb');if f then f:close();return true end end
local prefix='Interface\\AddOns\\KeepersWarCommand\\Media\\'
local missing={}
for key,path in pairs(D.skins.trogdor.textures) do
 local rel=path:gsub('^'..prefix:gsub('[%^%$%(%)%%%.%[%]%*%+%-%?]','%%%0'),''):gsub('\\','/')
 if path:sub(1,#prefix)~=prefix or not exists('KeepersWarCommand/Media/'..rel) then missing[#missing+1]=key..'='..rel end
end
H.Check('every Trogdor pack texture is an existing shipped Media file',#missing==0,table.concat(missing,', '))
H.Check('neutral skin references no art',next(D.skins.neutral.textures)==nil)

local toc=io.open('KeepersWarCommand/KeepersWarCommand.toc'):read('*a')
local order={'UI/WarRoomSkin.lua','UI/Design/Tokens.lua','UI/Design/Ranks.lua','UI/Design/Portrait.lua','UI/Design/Brand.lua','UI/Design/Widgets.lua'}
local last,okOrder=0,true
for _,name in ipairs(order) do
 local at=toc:find(name,1,true)
 if not at or at<last then okOrder=false end
 last=at or last
end
H.Check('TOC loads the design files in dependency order after the skin',okOrder)
local files={'Tokens','Ranks','Portrait','Brand','Widgets'}
local clean,why=true,nil
for _,n in ipairs(files) do
 local src=io.open('KeepersWarCommand/UI/Design/'..n..'.lua'):read('*a')
 for _,bad in ipairs({'KWCDB','KeepersRaid','RaidTools','RaidSignup','WarSpoils','RaidCommand','KWCC','KeepersWarCommand_Command'}) do
  -- Comments may mention SavedVariables; code must not touch them.
  local code=src:gsub('%-%-[^\n]*','')
  if code:find(bad,1,true) then clean=false;why=n..' mentions '..bad end
 end
end
H.Check('design files never touch SavedVariables, Raid Tools or KWCC',clean,why)
H.Check('framework adds no new SavedVariables or event listeners',(function()
 for _,n in ipairs(files) do
  local src=io.open('KeepersWarCommand/UI/Design/'..n..'.lua'):read('*a')
  if src:find('RegisterEvent',1,true) or src:find('SetScript%(%s*[\'"]OnEvent') then return false end
 end
 return true end)())
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('design_assets') and 0 or 1)
