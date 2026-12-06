-- KWC 3.0 playable pages: shell routing, leaderboard, bounty board, dashboard, branding.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
w:AddMember({name='Brakka',rank=2,guid='Player-1-0000000B'})
w:AddMember({name='Cinder',rank=2,guid='Player-1-0000000C'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local V=K.V3;local D=K.Design
H.Check('V3 modules load',V and V.Shell and V.Data and V.Pages and V.Pages.Leaderboards and V.Pages.Bounties and V.Pages.Dashboard)
H.Check('V3 is the default in the dev build',V.Shell.Enabled()==true)

local now=c.env.time()
c.env.KWCDB.pvp=c.env.KWCDB.pvp or {}
local function honor(name,v) c.env.KWCDB.pvp[name]={honor={available=true,lifetime=v,lastRead=now}} end
honor('Ash Ember',900);honor('Brakka',5400);honor('Cinder',120)
local L=V.Data.Leaders('lifetime')
H.Check('leaders sorted by value with no invented race/rank',#L>=3 and L[1].name:find('Brakka') and L[1].value==5400 and L[1].race==nil and L[1].rank==nil)
local pos,total=V.Data.MyPosition('lifetime')
H.Check('my position computed',pos==2 and total>=3)

-- shell opens the leaderboard page and renders rows
local ok=V.Shell.Show('leaderboards')
H.Check('leaderboards page shown',ok==true and V.Shell.IsShown() and V.Shell.Current().key=='leaderboards')
local LB=V.Pages.Leaderboards
LB.board='lifetime';V.Shell.Update()
H.Check('lifetime board lists ranked rows',LB.state.total>=3 and LB.state.ranked==3 and LB.rows[1].state.value==5400 and LB.rows[1].state.position==1)
H.Check('first row uses the legendary tier',LB.rows[1].state.tier=='legendary')
H.Check('detail shows the selected leader',LB.detail.state.name and LB.detail.state.hk==5400)
-- rows stack by real height: no overlap, pager below the last visible row
LB.query='';LB.offset=0;V.Shell.Update()
do
 local function y(r) local _,_,_,_,v=r:GetPoint(#r.points) return -v end
 local ok=true
 for i=1,LB.state.shown-1 do local a,b=LB.rows[i],LB.rows[i+1];if y(a)+a:GetHeight()>y(b) then ok=false end end
 local last=LB.rows[LB.state.shown]
 local _,_,_,_,py=LB.pager:GetPoint(#LB.pager.points)
 H.Check('rows never overlap and paging sits below the final row',ok and -py>=y(last)+last:GetHeight())
end
LB.query='cind';V.Shell.Update()
LB.selected={name='Nobody Visible'};V.Shell.Update()
H.Check('a selection outside the filtered result falls back to a visible result',LB.selected==nil and LB.detail.state.name==LB.list[1].name)
LB.query='zzzznomatch';V.Shell.Update()
H.Check('empty result clears the detail portrait and rank',LB.detail.state.empty and not LB.detail.portrait:IsShown() and not LB.detail.rank:IsShown())
LB.query='cind';V.Shell.Update()
H.Check('search filters the board',LB.state.total==1 and LB.rows[1].state.name:find('Cinder'))
LB.query='';V.Shell.Update()

-- bounty board: post, list, status flow
local O=K.Operations
local okb=O.AddBounty('Arthasx',{target='Arthasx',reason='Camps the flight master',reward='500g'})
H.Check('bounty posted through the existing engine',okb==true and #c.env.KWCDB.bounties==1)
V.Shell.Show('bounties');local BB=V.Pages.Bounties;V.Shell.Update()
H.Check('poster board shows the active bounty',BB.state.total==1 and BB.posters[1].state.target=='Arthasx' and BB.posters[1].state.tier=='legendary')
BB.view='list';V.Shell.Update()
H.Check('list mode shows a bounty row',BB.items[1] and BB.items[1].state.target=='Arthasx' and BB.items[1].state.stamp=='ACTIVE')
-- dossier: facts are labelled once (no embedded poster), one primary action, visible actions stacked without gaps
do
 local d=BB.drawer
 local ys={}
 for _,a in ipairs(d.acts) do local bt=d.btn[a[1]];if bt:IsShown() then local _,_,_,_,y=bt:GetPoint(#bt.points);ys[#ys+1]=y end end
 local ordered=true;for i=2,#ys do if ys[i]>=ys[i-1] then ordered=false end end
 H.Check('drawer is a dossier with no duplicated poster and stacked actions',d.poster==nil and d.reward.text~=nil and d.status.text~=nil and d.btn.claim.variant=='primary' and ordered)
end
BB.selected=nil;V.Shell.Update()
BB:Act('complete')
V.Shell.Update()
H.Check('complete moves it to closed with its own stamp',c.env.KWCDB.bounties[1].status=='COMPLETED' and BB.state.total==0)
BB.filter='ALL';V.Shell.Update()
H.Check('closed bounty shows COMPLETED stamp',BB.items[1].state.stamp=='COMPLETED')
BB:Act('reopen');V.Shell.Update()
H.Check('reopen restores it',c.env.KWCDB.bounties[1].status=='ACTIVE')
BB.form.fields.target:SetText('Sylwind');BB.form.fields.reward:SetText('50g');BB:SubmitForm()
H.Check('composer posts a bounty',#c.env.KWCDB.bounties==2)

-- dashboard
V.Shell.Show('dashboard');V.Shell.Update()
local DB=V.Pages.Dashboard
H.Check('dashboard counts bounties and reporting members',DB.state.bounties==2 and DB.state.reporting>=0)

-- routing
local calls={}
V.Shell.legacyShow=function(k) calls[#calls+1]=k end
local keep=V.Shell.pages.settings;V.Shell.pages.settings=nil
V.Shell.Show('settings');V.Shell.pages.settings=keep
H.Check('a page without a 3.0 implementation opens the 3.0 dashboard, never the 2.0 window',#calls==0 and V.Shell.IsShown() and V.Shell.Current().key=='dashboard')
K.UI.Open('bounties')
H.Check('K.UI.Open routes implemented pages to 3.0',V.Shell.IsShown() and V.Shell.Current().key=='bounties')
V.Shell.SetEnabled(false)
H.Check('flag off returns to the 2.0 router',V.Shell.Enabled()==false)
V.Shell.SetEnabled(true)

-- retired features: no nav entry, no 3.0 page, notice instead of a window
local keys={};for _,r in ipairs(D.Nav.Rows('dashboard')) do if r.key then keys[r.key]=true end end
H.Check('3.0 nav has no LFG or raid entries',not keys.lfg and not keys.raids and not keys.services)
V.Shell.Frame():Hide()
c.printed={};K.UI.Open('Guild LFG');K.UI.Toggle('raids');K.Commands.Run('lfg')
H.Check('retired names print the notice and open nothing',not V.Shell.IsShown() and not (K.WarRoom2.IsShown and K.WarRoom2.IsShown()))
H.Check('3.0 pages table has no retired pages',V.Shell.pages.lfg==nil and V.Shell.pages.raids==nil)

-- branding
c.env.KWCDB.settings.ui3Skin='neutral';V.Shell.ApplyBrand()
H.Check('skin override applies',D.CurrentSkin and D.CurrentSkin()=='neutral' or V.Shell.brand.skin=='neutral')
c.env.KWCDB.settings.ui3Skin=nil

-- weekly tab: hidden without the engine, honest note and rows with it
V.Shell.Show('leaderboards')
local realWR,realWI=K.PvP.WeeklyRankings,K.PvP.WeeklyInfo
K.PvP.WeeklyRankings=nil;K.PvP.WeeklyInfo=nil -- simulate an engine without weekly support
LB.board='weekly';V.Shell.Update()
H.Check('weekly tab hidden and board falls back without the engine',LB.board=='world' and LB.tabs[2]:IsShown()==false)
local realRank=K.PvP.Rankings
K.PvP.WeeklyRankings=function() return {} end
K.PvP.WeeklyInfo=function() return {week='2026-W49',boundary='UTC Monday 00:00'} end
K.PvP.Rankings=function(m) if m=='weekly' then return {{name='Brakka',value=42,status='Partial',snapshot={at=1}},{name='Cinder',status='Awaiting Stats'}} end return realRank(m) end
LB.board='weekly';V.Shell.Update()
H.Check('weekly tab shows with the engine and lists weekly rows',LB.tabs[2]:IsShown()==true and LB.state.board=='weekly' and LB.list[1].name=='Brakka' and LB.list[1].value==42 and LB.state.ranked==1)
H.Check('weekly note is explicit about scope and partial data',LB.note:GetText():find('WORLD PVP HKS ONLY',1,true)~=nil and LB.note:GetText():find('PARTIAL',1,true)~=nil and LB.note:GetText():find('2026-W49',1,true)~=nil)
LB.board='world';V.Shell.Update()
H.Check('note clears on other boards',LB.note:GetText()=='')
K.PvP.Rankings=realRank;K.PvP.WeeklyRankings=realWR;K.PvP.WeeklyInfo=realWI
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('v3_pages') and 0 or 1)
