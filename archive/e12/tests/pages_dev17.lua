-- Dev.17: Guild Hall empty states, reachable actions, permissions and widths.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local function boot(name)
 local c=w:Client(name);w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(8);return c
end
local c=boot('Grom Warcry');local m=boot('Ash Ember')
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function find(client,label)
 for _,o in ipairs(client.allWidgets) do if o.kind=='FontString' and o:GetText()==label and visible(o) then return o end end
end
local function button(client,label)
 for _,o in ipairs(client.allWidgets) do
  if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and visible(o) and o.scripts.OnClick then return o end
 end
end
local function click(client,label) local b=button(client,label);if b then b.scripts.OnClick(b);return true end end
local K,W=c.env.KWC,c.env.KWC.WarRoom2

H.Check('retired LFG and raid pages are absent from navigation',W.pages.lfg==nil and W.pages.raids==nil and W.pages.services~=nil)
for _,page in ipairs({'Guild LFG','Raid Tools','WarSpoils'}) do
 c.printed={};c.env.KWC.UI.Open(page)
 local output=table.concat(c.printed,'\n')
 H.Check('retired direct route '..page..' gives a notice',output:find('not part of KWC 3.0',1,true)~=nil,output)
end

W.Show('services');w:Advance(2)
local box=W.pages.services
local function search(text)
 for _,o in ipairs(c.allWidgets) do
  if o.kind=='EditBox' and visible(o) and o.scripts.OnTextChanged then o:SetText(text);o.scripts.OnTextChanged(o);return o end
 end
end
local edit=search('zzzz-nothing');w:Advance(1)
H.Check('empty Guild Services offers to show everything',find(c,'No matching records')~=nil and button(c,'Show all records')~=nil,c.errors[1])
H.Check('showing all records clears the search',click(c,'Show all records') and edit:GetText()=='')
H.Check('publishing controls stay available',find(c,'Share my professions')~=nil and button(c,'Publish open profession')~=nil)
for _,case in ipairs({{900,560},{1180,760},{1600,960}}) do
 W.Show('services');W.Frame():SetSize(case[1],case[2]);W.FitWindow();w:Advance(0.5)
 local narrow={}
 W.Show('services');w:Advance(0.5)
 H.Check(('Guild Hall runs at %dx%d'):format(case[1],case[2]),#c.errors==0 and #m.errors==0,table.concat(c.errors,'|'))
end
local P=K.WarRoomPages
for _,limit in ipairs({366,336,346}) do
 local host=c.env.CreateFrame('Frame',nil,c.env.UIParent);local pane=c.env.CreateFrame('Frame',nil,host);host.width=638
 P.FitDetail(host,pane,0.4,limit,400)
 H.Check(('detail %d keeps a usable list at minimum width'):format(limit),pane:GetWidth()==limit and 638-limit-18>=250,pane:GetWidth())
end
H.Check('no Lua errors',#c.errors==0 and #m.errors==0,table.concat(c.errors,'|'))
os.exit(H.Summary('pages_dev17') and 0 or 1)
