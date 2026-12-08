-- Sidebar grouping, order, officer visibility, selection highlight and spacing.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(6)
local W=c.env.KWC.WarRoom2
c.env.KWC.V3.Shell.SetEnabled(false) -- covers 2.0 routing; the 3.0 routes are tested in tests/v3_*.lua
-- Stand-in for the officer companion's page, registered the way it registers.
local officer=true
W.Register({id='officer-command',title='War Council',group='guild',CanShow=function() return officer end,Build=function() end})
W.Show('dashboard')

local function buttons()
 local out={}
 for _,b in ipairs(c.allWidgets) do if rawget(b,'page') and rawget(b,'bar') and b:IsShown() then out[#out+1]=b end end
 table.sort(out,function(a,b) return a.contentTop<b.contentTop end)
 return out
end
local function headers()
 local out={}
 for _,t in ipairs(c.allWidgets) do
  local text=t.kind=='FontString' and t:GetText()
  if (text=='WAR ROOM' or text=='GUILD SUPPORT' or text=='ADVANCED' or text=='HONORS' or text=='GUILD') and t:IsShown() and t:GetNumPoints()==1 then
   local point,_,_,x,y=t:GetPoint();if point=='TOPLEFT' and x==18 then out[#out+1]={text=text,top=-y} end
  end
 end
 return out
end
local function listing()
 local rows=headers()
 for _,b in ipairs(buttons()) do rows[#rows+1]={text=b.text:GetText(),top=b.contentTop} end
 table.sort(rows,function(a,b) return a.top<b.top end)
 local out={};for _,r in ipairs(rows) do out[#out+1]=r.text end
 return table.concat(out,' | ')
end
local expected='WAR ROOM | Dashboard | Leaderboards | World PvP | Bounty Board | Guild Rivalries | Calls to Arms | Guild Records | '..
 'GUILD SUPPORT | War Council | ADVANCED | Alerts | Settings'
H.Check('officer sees the three groups in order',listing()==expected,listing())

local function spacing(label)
 local list,previous,clean=buttons(),0,true
 for _,b in ipairs(list) do
  if b.contentTop<previous then clean=false end
  previous=b.contentTop+b:GetHeight()
 end
 H.Check(label..' buttons do not overlap',clean)
 local headed=true
 for _,h in ipairs(headers()) do for _,b in ipairs(list) do
  if h.top>=b.contentTop and h.top<b.contentTop+b:GetHeight() then headed=false end
 end end
 H.Check(label..' headings are clear of buttons',headed)
 -- 560 minimum window height less the 72 brand block and 32 footer.
 H.Check(label..' rail fits the minimum window',previous<=560-72-32,previous)
end
spacing('officer')
for _,b in ipairs(buttons()) do
 local id=b.page.id
 W.Show(id)
 local selected={}
  for _,other in ipairs(buttons()) do if other.bar:IsShown() then selected[#selected+1]=other.page.id end end
 H.Check('navigating to '..id..' highlights only it',W.Current().id==id and table.concat(selected,',')==id,table.concat(selected,','))
end
H.Check('Guild Services and Guild Hall are gone from the rail',(function() for _,b in ipairs(buttons()) do if b.hall or b.page.id=='services' then return false end end return W.pages.services==nil and W.hallTabs:IsShown()==false end)())
c.env.KWC.UI.Open('Guild Services');H.Check('old Guild Services link opens the dashboard instead',W.Current().id=='dashboard',W.Current() and W.Current().id)
H.Check('Guild Records sits in the War Room group',(function() W.Show('records');return W.pageGroup:GetText()=='WAR ROOM' end)())

officer=false
W.Show('officer-command')
H.Check('a non-officer cannot open War Council',W.Current().id=='dashboard')
H.Check('non-officer list omits War Council and its empty group heading',listing()==(expected:gsub(' | GUILD SUPPORT | War Council','')),listing())
spacing('member')
H.Check('no Lua errors',#c.errors==0 and not table.concat(c.printed,'\n'):find('Interface error',1,true),c.errors[1])
os.exit(H.Summary('nav_groups') and 0 or 1)
