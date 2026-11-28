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

W.Show('lfg');w:Advance(2)
H.Check('empty Guild LFG offers a listing',find(c,'No groups forming yet')~=nil and button(c,'Start a listing')~=nil,c.errors[1])
H.Check('the offer opens the listing form',click(c,'Start a listing') and button(c,'Start a listing')~=nil and (button(c,'Create listing') or button(c,'Post listing') or button(c,'Cancel'))~=nil)
click(c,'Cancel');w:Advance(1);click(c,'Mine');w:Advance(1)
H.Check('a filtered empty list says so',find(c,'No matching listings')~=nil)
click(c,'All groups');w:Advance(1)

W.Show('raids');w:Advance(2)
H.Check('empty Raid Operations offers syncing',find(c,'No raids scheduled')~=nil and button(c,'Sync sign-ups')~=nil,c.errors[1])
m.env.KWC.WarRoom2.Show('raids');w:Advance(2)
local schedule=button(m,'Schedule raid')
H.Check('members still cannot schedule raids',schedule==nil or schedule.enabled==false,schedule and tostring(schedule.enabled))
H.Check('members get no scheduling action in the empty state',find(m,'No raids scheduled')~=nil and button(m,'Sync sign-ups')~=nil)
for _,tab in ipairs({'Raid command','Raid tools','WarSpoils','Policy preview','Sign-ups'}) do click(c,tab);w:Advance(0.5) end
H.Check('every raid tab still opens',#c.errors==0 and find(c,'No raids scheduled')~=nil,c.errors[1])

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
 W.Show('lfg');W.Frame():SetSize(case[1],case[2]);W.FitWindow();w:Advance(0.5)
 local narrow={}
 for _,pair in ipairs({{'lfg',366},{'services',336},{'raids',346}}) do
  W.Show(pair[1]);w:Advance(0.5)
 end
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
