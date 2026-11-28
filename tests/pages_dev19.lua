-- Dev.19: honest Guild Records states, Dashboard bounty columns, leaderboard
-- navigation and Raid Operations presentation.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
local names={'Grom Warcry','Zed Zero','Una Missing','Ola Off','Pat Partial','Ned Nothing'}
for i,name in ipairs(names) do w:AddMember({name=name,rank=i==1 and 1 or 3,guid=('Player-1-%08X'):format(100+i)}) end
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(10)
local K=c.env.KWC;local W=K.WarRoom2
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function texts() local t={};for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and visible(o) then t[o:GetText() or '']=(t[o:GetText() or ''] or 0)+1 end end;return t end
local function has(fragment) for text in pairs(texts()) do if text:find(fragment,1,true) then return true end end end
local function button(label) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and visible(o) and o.scripts.OnClick then return o end end end
local function click(label) local b=button(label);if b then b.scripts.OnClick(b);w:Advance(0.5);return true end end
local function id(name) return assert(K.CurrentGuildMember(name),name) end

-- Records as this client would hold them (only read by the page).
c.env.KWCDB.guildRecords=c.env.KWCDB.guildRecords or {members={},sharing={}}
local members=c.env.KWCDB.guildRecords.members
members[id('Zed Zero')]={withdrawn=0,groups={[7]={rev=1,rows={0,0,0}}}}
members[id('Una Missing')]={withdrawn=0,groups={[7]={rev=1,rows={}}}}
members[id('Ola Off')]={withdrawn=5,groups={}}
members[id('Pat Partial')]={withdrawn=0,groups={[1]={rev=1,rows={4}}}}
members[id('Ned Nothing')]=nil
c.env.KWCDB.pvp[id('Ned Nothing')]={kills=3,weekly={},honor={}}
local original=K.PvP.Rankings
K.PvP.Rankings=function(metric) local out=original(metric) or {};out[#out+1]={name='Ned Nothing',value=7};return out end
W.Show('records');w:Advance(1)
local page=W.pages.records
local function listed(name)
 for _,o in ipairs(c.allWidgets) do
  if o.item and o.val and visible(o) then end
 end
 for _,o in ipairs(c.allWidgets) do
  if o.data and o.ScrollTo then for _,r in ipairs(o.data) do if r.name==name and (r.rank or r.missing) then return r end end end
 end
end
local zed=listed('Zed Zero')
H.Check('zero deaths is a ranked figure, shown as 0',zed~=nil and zed.value==0 and zed.rank~=nil and zed.missing==nil,zed and tostring(zed.value))
local expect={['Una Missing']='unavailable',['Ola Off']='off',['Pat Partial']='partial',['Ned Nothing']='none'}
for name,reason in pairs(expect) do
 local r=listed(name)
 H.Check(name..' is listed without a rank as '..reason,r~=nil and r.missing==reason and r.value==nil and r.rank==nil,r and tostring(r.missing))
end
H.Check('the note counts figures and gaps',has('without one (listed last, never counted as zero)'))
H.Check('stored records are not altered by viewing',members[id('Ola Off')].withdrawn==5 and next(members[id('Ola Off')].groups)==nil and members[id('Ned Nothing')]==nil)
-- The rail also has a "Guild Records" button, so use the page's own tab.
local halls=page.bar.seg.segs[4];halls.scripts.OnClick(halls);w:Advance(0.5)
H.Check('the boards tab has no missing-member rows',not has('listed last'))
click('Lifetime');H.Check('records page runs cleanly',#c.errors==0,c.errors[1])

-- Dashboard
K.Operations.AddBounty('x',{target='Aurelius Emberwarden',location='Ashenvale',reason='r',reward='25 gold'});w:Advance(5)
W.Show('dashboard');w:Advance(1)
local line
for _,o in ipairs(c.allWidgets) do if o.preview and o.SizeColumns and visible(o) then line=o end end
H.Check('bounty previews carry their own fields',line~=nil and line.preview.name=='Aurelius Emberwarden' and line.preview.reward=='25 gold' and line.preview.zone=='Ashenvale')
line.width=460;line:SizeColumns()
local function x(text) return select(4,text:GetPoint()) end
H.Check('wide previews read name, reward, zone, age',line.reward:IsShown() and x(line.text)<x(line.reward) and x(line.reward)<x(line.zone) and x(line.zone)<x(line.meta) and x(line.meta)+line.meta:GetWidth()<=460)
line.width=300;line:SizeColumns()
H.Check('narrow previews return to one line',not line.reward:IsShown() and line.text:GetText()==line.fullText)
H.Check('tiles name their metrics',(texts()['Open bounties'] or 0)>=1 and (texts()['Upcoming raids'] or 0)>=1,tostring(texts()['Open bounties'])..' '..tostring(texts()['Upcoming raids']))

-- Leaderboards
K.PvP.Rankings=function() local out={};for i=1,60 do out[i]={name='Member '..i,value=1000-i} end;out[45]={name=K.PvP.PlayerName(),value=10};return out end
W.Show('leaderboards');w:Advance(1)
local list=W.pages.leaderboards.boards.world;list.height=220
H.Check('Show my rank is offered when you have a row',button('Show my rank')~=nil and button('Show my rank').enabled~=false)
click('Show my rank')
H.Check('it scrolls toward your row',list.offset>0,list.offset)
K.PvP.Rankings=function() return {} end;W.pages.leaderboards:Update()
H.Check('without a row the button explains itself',button('Show my rank').enabled==false and has('No scores shared yet'))
K.PvP.Rankings=original

-- Raid Operations
W.Show('raids');w:Advance(1)
click('Raid command');H.Check('Raid command explains an empty group',has('Not in a group'),c.errors[1])
click('Raid tools');H.Check('Raid tools carry a section heading',texts()['Attendance']~=nil and (texts()['Attendance'] or 0)>=2,texts()['Attendance'])
click('WarSpoils');H.Check('WarSpoils shows its empty state and sync',has('No WarSpoils records yet') and button('Request sync')~=nil)
click('Sign-ups')
for _,case in ipairs({{900,560},{1180,760},{1600,960}}) do
 W.Show('dashboard');W.Frame():SetSize(case[1],case[2]);W.FitWindow();w:Advance(0.5)
 for _,p in ipairs({'dashboard','records','leaderboards','raids'}) do W.Show(p);w:Advance(0.5) end
 H.Check(('Dev.19 pages run at %dx%d'):format(case[1],case[2]),#c.errors==0,table.concat(c.errors,'|'))
end
os.exit(H.Summary('pages_dev19') and 0 or 1)
