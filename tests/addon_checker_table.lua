-- Addon Checker results table (simulated): statuses come only from what replies prove.
local H=dofile('tests/harness/wow.lua')
local w=H.World({guildName='Iron Pact'})
local names={'Test Player','Friend Same','Friend Older','Friend Newer','Friend Wire','Friend Legacy','Friend Silent'}
for i,n in ipairs(names) do w:AddMember({name=n,rank=3,guid=('Player-1-%08X'):format(100+i)}) end
local c=w:Client('Test Player');c.guildID=4242
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(6)
local K=c.env.KWC
K.V3.Shell.SetEnabled(false)
local R=K.CheckerReport
H.Check('version comparison: equal, older dev build, newer release, unreadable',
 R.Compare('3.0.0-dev.6','3.0.0-dev.6')=='same' and R.Compare('3.0.0-dev.2','3.0.0-dev.6')=='older' and R.Compare('3.1.0','3.0.0-dev.6')=='newer'
 and R.Compare('3.0.0','3.0.0-dev.6')=='newer' and R.Compare('weird','3.0.0-dev.6')=='different')
local rows0=R.Build()
H.Check('before any check: only this client is listed and the empty state asks for a check',#rows0.rows>=1 and rows0.rows[1].status=='self' and select(1,R.Summary(rows0))=='No check yet.')
K.AddonChecker.lastRequest=c.env.time()
local function reply(sender,prefix,msg) w:Fire(c,'CHAT_MSG_ADDON',prefix,msg,'GUILD',sender) end
reply('Friend Same','KWCCHK','R|'..K.version)
reply('Friend Older','KWCCHK','R|3.0.0-dev.2')
reply('Friend Newer','KWCCHK','R|3.1.0')
reply('Friend Wire','KWCCHK','V9|R|3.0.0')
reply('Friend Legacy','KWC3','2;CTA;legacy-payload')
local checking=R.Build()
local statuses={}
for _,r in ipairs(checking.rows) do statuses[r.name]=r.status end
H.Check('each reply is classified from what it proves',statuses['Friend Same']=='same' and statuses['Friend Older']=='older' and statuses['Friend Newer']=='newer'
 and statuses['Friend Wire']=='incompatible' and statuses['Friend Legacy']=='legacy',
 table.concat((function() local t={};for k,v in pairs(statuses) do t[#t+1]=k..'='..v end;return t end)(),','))
H.Check('while the check is fresh, a missing reply is Waiting, not "not installed"',statuses['Friend Silent']=='waiting' and checking.checking)
w:Advance(30);K.AddonChecker.lastRequest=c.env.time()-60
for _,sender in ipairs({'Friend Same','Friend Older','Friend Newer','Friend Wire'}) do end
local done=R.Build()
local s2={};for _,r in ipairs(done.rows) do s2[r.name]=r.status end
H.Check('after the wait a silent online guildmate is "No reply" (never "not installed")',s2['Friend Silent']=='none' and R.STATUS.none.text=='No reply')
local sum,state=R.Summary(done)
H.Check('summary counts replies, up to date, updates, newer, older KWC, incompatible and no reply',sum:find('replied',1,true) and sum:find('need an update',1,true) and sum:find('newer',1,true) and sum:find('incompatible',1,true) and sum:find('no reply',1,true),sum)
H.Check('self row first, no-reply rows last',done.rows[1].status=='self' and done.rows[#done.rows].status=='none')
-- The Settings page shows it in a fixed-height scrollable table that cannot overflow its card.
local W=K.WarRoom2
W.Show('settings');w:Advance(0.5)
local sp=W.pages.settings
local t=sp.ac.table
t:Update()
H.Check('the page table lists every row in a scrollable list with a fixed height',t.list.data and #t.list.data==#done.rows and t:GetHeight()>0 and t.list:GetHeight()==R.ROWS*(R.ROW_H+1))
H.Check('card is tall enough for the table (no clipping)',sp.ac:GetHeight()>=t:GetHeight())
-- The results list scrolls on its own: the wheel moves the table, not the Settings page behind it.
local pageScroll=sp.content:GetParent()
local before=pageScroll.GetVerticalScroll and pageScroll:GetVerticalScroll() or 0
H.Check('the table has its own mouse-wheel scrolling',type(t.list.scripts.OnMouseWheel)=='function')
t.list.scripts.OnMouseWheel(t.list,-1)
H.Check('scrolling the table leaves the page scroll position alone',(pageScroll.GetVerticalScroll and pageScroll:GetVerticalScroll() or 0)==before)
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
print('addon_checker_table: done')
