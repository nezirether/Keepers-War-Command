-- War Room page: Bounty Board (post / view / sight / claim / complete / reopen).
-- Rules live in Engine/Operations.lua (owner or officer edits; creator, War
-- Council or Warchief deletes; tombstones prevent resurrection).
local K=KWC
local Kit,S,P,W=K.Kit,K.WarRoomSkin,K.WarRoomPages,K.WarRoom2
local OWNER=S.OWNER
local O=function() return K.Operations end

local page={id='bounties',title='Bounty Board',subtitle='Mark enemies, report sightings, claim the kill.',group='ops'}
local state={filter='ACTIVE',query='',selected=nil,mode='view'}
local view,form,sight={},{},{}
local list,slist,toolbar,board,drawer,back

-- Structured gold rewards ('50g', '1g 50s') render with the client's own coin icons; anything else stays text.
local function money(text)
 if type(text)~='string' or text=='' then return text end
 local L=K.V3 and K.V3.Ledger
 local copper=L and L.Parse and L.Parse(text)
 if copper and copper>0 and GetCoinTextureString then
  local ok,str=pcall(GetCoinTextureString,copper)
  if ok and type(str)=='string' and str~='' then return str end
 end
 return text
end
-- Native gold / silver / copper icons for ledger amounts (text fallback if the client lacks the helper).
local function coin(copper)
 copper=math.max(0,math.floor(tonumber(copper) or 0))
 if GetCoinTextureString then
  local ok,str=pcall(GetCoinTextureString,copper)
  if ok and type(str)=='string' and str~='' then return str end
 end
 local L=K.V3 and K.V3.Ledger
 return L and L.Money and L.Money(copper) or (copper..'c')
end
local function rewardText(text)
 if type(text)~='string' or text:match('^%s*$') then return S.Code('faint')..'Unspecified|r' end
 local L=K.V3 and K.V3.Ledger
 local copper=L and L.Parse and L.Parse(text)
 if copper==0 then return S.Code('faint')..'No gold offered|r' end
 return money(text)
end
local BOUNTY_ICON='Interface\\Icons\\INV_Misc_Bone_HumanSkull_01' -- neutral Warcraft bounty icon for an unknown target
local function find(id) for _,e in ipairs(KWCDB and KWCDB.bounties or {}) do if e.id==id then return e end end end
local function target(e) return e.details and e.details.target or tostring(e.text or ''):match('^([^@%-|]+)') or e.text end
-- Search existing contract and sighting data; no new persisted or synced fields.
local function matchesBounty(e,query)
 local d=e.details or {}
 local bits={tostring(target(e) or ''),tostring(e.text or ''),tostring(e.author or ''),
  tostring(d.location or ''),tostring(d.reason or ''),tostring(d.reward or '')}
 for _,v in ipairs(e.sightings or {}) do
  bits[#bits+1]=tostring(v.zone or '')
  bits[#bits+1]=tostring(v.note or '')
 end
 return P.Matches(table.concat(bits,' '),query)
end
local function entries()
 local out={}
 for _,e in ipairs(KWCDB and KWCDB.bounties or {}) do
  local st=e.status or 'ACTIVE'
  local keep=state.filter=='ALL' or (state.filter=='ACTIVE' and st=='ACTIVE') or (state.filter=='CLOSED' and st~='ACTIVE')
  if keep and matchesBounty(e,state.query) then out[#out+1]=e end
 end
 table.sort(out,function(a,b)
  local sa,sb=(a.status or 'ACTIVE')=='ACTIVE',(b.status or 'ACTIVE')=='ACTIVE'
  if sa~=sb then return sa end
  local la=a.sightings and a.sightings[1] and a.sightings[1].receivedAt or a.created or 0
  local lb=b.sightings and b.sightings[1] and b.sightings[1].receivedAt or b.created or 0
  return la>lb
 end)
 return out
end
-- Guild-wide contribution standings (Operations.BountyContributionStandings): read-only. Pledges are
-- self-reported and payouts are manual records; KWC verifies and moves no gold.
local function standings()
 local O=K.Operations
 if not (O and O.BountyContributionStandings) then return {},'Contribution standings are not part of this build yet.' end
 local ok,res,reason=pcall(O.BountyContributionStandings,state.query,50)
 if not ok or type(res)~='table' then return {},(ok and reason) or 'Contribution standings are unavailable.' end
 local out={}
 for _,r in ipairs(res.members or {}) do out[#out+1]=r end
 return out,nil,res
end
local function fillStanding(row,r)
 row.tooltipName=r.member
 row.title:SetText('#'..(r.rank or '-')..'  '..tostring(P.Who(r.member)))
 row.sub:SetText('Pledged '..coin(r.pledgedCopper)..S.Code('faint')..'  self-reported|r')
 row.meta:SetText('Paid '..coin(r.payoutReceiptCopper));row.meta2:SetText(S.Code('faint')..'manual record|r')
 row.metaWidth=170
 row:Tone((r.pledgedCopper or 0)>0 and 'warn' or 'faint')
end
local function act(fn) return function() Kit.Safe(fn);W.Refresh(true) end end
local function canManage(e)
 local me=P.Me()
 return K.SameGuildMember(e.author,me) or tostring(e.author):lower()==me:lower() or K.IsOfficer()
end
local TONE={ACTIVE='warn',COMPLETED='good',CANCELLED='faint'}

-- Wide lists read as a table; narrower rows keep the stacked layout.
local TABLE_WIDTH,ICON_SPACE=520,48
local COLUMNS={
 {key='target',flex=2,min=140},{key='reward',flex=1,min=64,drop=2},{key='location',flex=1.4,min=90,drop=1},
 {key='seen',width=62},{key='status',width=64},
}
local function columnsFor(width) return P.Columns(width-ICON_SPACE-12,COLUMNS,10) end
local function layoutRow(row)
 local width=row:GetWidth()
 local e=row.item
 if not e or not row.location then return end
 if width<TABLE_WIDTH then
  if row.tabled then
   row.tabled=nil
   row.meta:ClearAllPoints();row.meta:SetPoint('TOPRIGHT',-12,-9);row.meta:SetJustifyH('RIGHT')
   row.meta2:ClearAllPoints();row.meta2:SetPoint('TOPRIGHT',row.meta,'BOTTOMRIGHT',0,-4);row.meta2:SetJustifyH('RIGHT')
   row.location:ClearAllPoints();row.location:SetPoint('RIGHT',row,'RIGHT',-85,0)
  end
  return
 end
 row.tabled=true
 local columns=columnsFor(width)
 local function place(text,column)
  if not column then text:Hide();return end
  text:ClearAllPoints();text:SetPoint('LEFT',row,'LEFT',ICON_SPACE+column.x,0);text:SetWidth(column.w);text:SetJustifyH('LEFT');text:Show()
 end
 local d=e.details or {}
 local sighting=e.sightings and e.sightings[1]
 local posted=d.location or tostring(e.text or ''):match('@%s*([^|]+)')
 row.sub:SetText((d.reward and d.reward~='') and (S.Code('accentText')..money(d.reward)..'|r') or S.Code('faint')..'-|r')
 row.location:SetText(P.Where(sighting and sighting.zone or (posted and posted~='' and posted) or 'Unknown'))
 place(row.title,columns.target);place(row.sub,columns.reward);place(row.location,columns.location)
 place(row.meta,columns.seen);place(row.meta2,columns.status)
end

local function fillRow(row,e)
 local st=e.status or 'ACTIVE'
 -- The approved faction row plate (as World PvP) replaces the flat grey fill; hover and selection overlays stay on top.
 if not row.plate then
  row.plate=P.Slices(row,'BACKGROUND',0);row.bg:SetAlpha(0)
  row:HookScript('OnSizeChanged',function(r,w) if w>0 then P.FitSlices(r.plate,P.PlatePath('row_normal'),20,20,512,64,w,38) end end)
 end
 P.FitSlices(row.plate,P.PlatePath('row_normal'),20,20,512,64,row:GetWidth()>0 and row:GetWidth() or 500,38)
 P.TintSlices(row.plate,1,0.9,0.84)
 if row.tabled then
  row.item=nil;row:LayoutText();row.sub:Show()
 end
 row:Tone(TONE[st] or 'faint')
 row.metaWidth=65
 S.RowIcon(row,S.AssetPath('iconScroll'))
 row.icon:SetTexCoord(0,1,0,1)
 -- Verified identity (guild profile, or enemy evidence KWC saw) wears the shared portrait; an unknown
 -- target keeps the original scroll icon rather than a guess.
 local PT=K.Design.Portrait
 if not row.portrait then
  row.portrait=PT.Build(row,30,{unknownIcon=BOUNTY_ICON});row.portrait:SetPoint('CENTER',row.iconWell,'CENTER');row.portrait:SetFrameLevel(row.iconWell:GetFrameLevel()+3)
 end
 row.identity=PT.AnyIdentity(target(e))
 row.portrait:Set(row.identity,target(e));row.portrait:Show();row.icon:Hide() -- verified race+class, or the native skull when unknown
 local rarity=tostring((e.details and e.details.rarity) or e.rarity or ''):lower()
 local frameKey=rarity=='epic' and 'bountyEpic' or rarity=='legendary' and 'bountyLegendary' or 'bountyStandard'
 if not row.v3BountyFrame then
  row.v3BountyFrame=S.AssetOverlay(row.iconWell,frameKey,'OVERLAY',7)
  row.v3BountyFrame:ClearAllPoints();row.v3BountyFrame:SetPoint('CENTER',row.iconWell,'CENTER')
 end
 row.v3BountyFrame:SetAsset(frameKey);row.v3BountyFrame:SetAspectHeight(34)
 row.v3BountyFrame:SetShown(S.AssetPath(frameKey)~=nil)
 row.title:SetText(P.Who(target(e)));row.tooltipName=target(e)
 local d=e.details or {}
 local s=e.sightings and e.sightings[1]
 local bits={}
 if s then bits[#bits+1]=S.Code('warn')..'Last seen '..tostring(P.Where(s.zone))..'|r'
 elseif d.location and d.location~='' then bits[#bits+1]='Last known '..tostring(P.Where(d.location))
 else bits[#bits+1]='No sighting reported' end
 if d.reward and d.reward~='' then bits[#bits+1]=S.Code('accentText')..money(d.reward)..'|r' end
 row.sub:SetText(table.concat(bits,'   '))
 local wide=row:GetWidth()>=385
 row.location:SetShown(wide)
 if wide then
  row.location:SetWidth(math.floor(row:GetWidth()*.31))
  local posted=d.location or tostring(e.text or ''):match('@%s*([^|]+)')
  row.location:SetText(P.Where(s and s.zone or (posted and posted~='' and posted) or 'Unknown'))
  row.title:SetPoint('RIGHT',row.location,'LEFT',-10,0)
  row.sub:SetPoint('RIGHT',row.location,'LEFT',-10,0)
  row.sub:SetText(d.reward and d.reward~='' and money(d.reward) or (st=='ACTIVE' and 'Open contract' or 'Closed contract'))
 end
 row.meta:SetText(s and (Kit.Age(s.receivedAt)..' ago') or Kit.Age(e.created))
 local claims=0;for _ in pairs(e.claims or {}) do claims=claims+1 end
 row.meta2:SetText(st=='ACTIVE' and (claims>0 and (claims..' claim'..(claims>1 and 's' or '')) or 'Hunt') or st)
 row:Select(state.selected==e.id)
 row.item=e;layoutRow(row)
end

------------------------------------------------------------------ view
-- Pinned header: identity, reward summary, primary actions, optional gold entry and tab strip stay above
-- the scroll area at every width; only the selected tab's content scrolls.
local function buildView(pane)
 local w=330
 view.pin=CreateFrame('Frame',nil,pane);view.pin:SetPoint('TOPLEFT',pane,'TOPLEFT',20,-14);view.pin:SetSize(w,100)
 view.pinStack=P.Stack(view.pin,w)
 view.head=P.DrawerHead(view.pin,w);view.head:Hide() -- kept for the shared drawer width loop; the card carries the title now
 view.card=P.IdentityCard(view.pin,w,{unknownIcon=BOUNTY_ICON})
 view.actions=CreateFrame('Frame',nil,view.pin);view.actions:SetSize(w,34)
 local A=view.actions
 view.btn={
  sight=S.Button(A,'Report Sighting','primary',function() state.mode='sight';sight.filled=false;page:Update() end,134,30),
  claim=S.Button(A,'Claim Kill','secondary',act(function() O().ClaimBounty(state.selected) end),96,30),
  contribute=S.Button(A,'Contribute Gold','secondary',function() state.contribute=not state.contribute;page:Update();if state.contribute then view.contribAmount.edit:SetFocus() end end,126,30),
  reopen=S.Button(A,'Reopen','primary',act(function() O().ChangeStatus('BOUNTY',state.selected,'ACTIVE') end),100,30),
 }
 view.btn.claim.tipBody='A claim tells the poster you took the kill. The poster or an officer confirms completion.'
 view.btn.contribute.tipBody='Add gold to this bounty. A pledge is self-reported; no gold is moved or held.'
 -- compact native-style gold entry (inline, no scrolling)
 view.contrib=CreateFrame('Frame',nil,view.pin);view.contrib:SetSize(w,76)
 S.Art(view.contrib,'panel','BACKGROUND')
 view.contribAmount=S.Field(view.contrib,'Gold to pledge (25, 1g 50s)',w-196,12,'Gold');view.contribAmount:SetPoint('TOPLEFT',view.contrib,'TOPLEFT',8,-4)
 view.contribOk=S.Button(view.contrib,'Contribute','primary',function() page.Pledge() end,92,28);view.contribOk:SetPoint('TOPRIGHT',view.contrib,'TOPRIGHT',-100,-22)
 view.contribNo=S.Button(view.contrib,'Cancel','ghost',function() state.contribute=false;page:Update() end,84,28);view.contribNo:SetPoint('TOPRIGHT',view.contrib,'TOPRIGHT',-8,-22)
 view.contribHint=S.Para(view.contrib,w-16,'faint',11);view.contribHint:SetPoint('TOPLEFT',view.contrib,'TOPLEFT',10,-58)
 view.contribAmount.edit:HookScript('OnTextChanged',function()
  local L=K.V3 and K.V3.Ledger
  local copper=L and L.Parse(view.contribAmount.edit:GetText() or '')
  local coin=copper and copper>0 and GetCoinTextureString and GetCoinTextureString(copper)
  view.contribHint:SetText(coin and ('Pledge '..coin..'. Self-reported; no gold moves.') or 'Self-reported; no gold moves.')
 end)
 view.contribAmount.edit:SetScript('OnEnterPressed',function(edit) edit:ClearFocus();page.Pledge() end)
 view.tabs=S.Segmented(view.pin,{{'details','Details'},{'sights','Sightings'},{'combat','Combat'},{'pot','Pot'}},function() return state.tab or 'details' end,function(v) state.tab=v;page:Update() end,74)
 -- scrolling tab content
 local scroll,c=P.DrawerBody(pane);view.scroll=scroll
 view.stack=P.Stack(c,w)
 view.terms=P.Section(c,'Contract',w)
 view.claims=P.Section(c,'Claims',w)
 view.sightings=P.Section(c,'Sightings',w)
 view.combat=P.Section(c,'Combat history',w)
 view.pot=P.Section(c,'Pot & payments',w)
 view.mine=P.Section(c,'Your bounty ledger',w)
 view.payAmount=S.Field(c,'Amount paid (e.g. 25 or 1g 50s)',w,12,'Gold')
 view.potWho=S.Field(c,'Claimant (payment receipt)',w,48,'Character name')
 view.potPay=S.Button(c,'Record payment','secondary',function() page.Pay() end,150,30);view.potPay.keepWidth=true
 view.potNote=S.Para(c,w,'faint',12)
 view.potNote:SetText('Pledges are self-reported and payments manually recorded. No escrow or gold transfer.')
 view.manageHead=S.Text(c,'kicker','faint');view.manageHead:SetText('POSTER AND OFFICER ACTIONS')
 view.manage=CreateFrame('Frame',nil,c);view.manage:SetSize(w,40)
 local M=view.manage
 view.btn.edit=S.Button(M,'Edit','secondary',function() state.mode='edit';form.filled=false;page:Update() end,80)
 view.btn.complete=S.Button(M,'Mark completed','secondary',act(function() O().ChangeStatus('BOUNTY',state.selected,'COMPLETED') end),140)
 view.btn.cancel=S.Button(M,'Withdraw','secondary',act(function() O().ChangeStatus('BOUNTY',state.selected,'CANCELLED') end),100)
 view.btn.record=S.Button(M,'Enemy record','ghost',function()
  local e=find(state.selected);if e then W.Show('pvp',{enemy=P.Short(target(e))}) end
 end,120)
 view.btn.report=S.Button(M,'Draft guild report','ghost',act(function() O().Report('BOUNTY',state.selected) end),160)
 view.btn.delete=S.Button(M,'Delete','danger',function()
  local id=state.selected
  S.Confirm('Delete this bounty?','It is removed for every guildmate and cannot come back from an old copy. This cannot be undone.','Delete',function()
   if O().Delete('BOUNTY',id) then
    state.selected=nil;state.detail=false;state.more=false;state.mode='view'
    local nextRow=entries();state.selected=nextRow[1] and nextRow[1].id or nil
    page:Update()
   end
   W.Refresh(true)
  end)
 end,90)
 view.btn.report.tipBody='Prepares a /g line in your chat box. Nothing is sent until you press Enter.'
 view.empty=S.Empty(c,'No bounty selected','Post a bounty on an enemy player. Guildmates are alerted when the target shows up on their screen in the open world.',w)
end
local ALL_VIEW={'card','actions','contrib','tabs','terms','claims','sightings','combat','pot','mine','payAmount','potWho','potPay','potNote','manageHead','manage','empty'}
local function renderView(e)
 local st,pin=view.stack,view.pinStack
 st:Reset();pin:Reset()
 for _,k in ipairs(ALL_VIEW) do view[k]:Hide() end
 view.head:Hide()
 local function anchorScroll(pinned)
  view.scroll:ClearAllPoints()
  if pinned then view.scroll:SetPoint('TOPLEFT',view.pin,'BOTTOMLEFT',0,-8) else view.scroll:SetPoint('TOPLEFT',view.pin:GetParent(),'TOPLEFT',20,-18) end
  view.scroll:SetPoint('BOTTOMRIGHT',view.pin:GetParent(),'BOTTOMRIGHT',-16,16)
 end
 if not e then view.pin:Hide();anchorScroll(false);st:Place(view.empty,60);return end
 view.pin:Show();view.pin:SetWidth(pin.width)
 if state.contribLast~=e.id then state.contribute=false;state.contribLast=e.id end
 local status=e.status or 'ACTIVE'
 local active=status=='ACTIVE';local manage=canManage(e)
 local PT=K.Design.Portrait
 local name=target(e)
 local id=PT.AnyIdentity(name)
 local d0=e.details or {}
 local s1=e.sightings and e.sightings[1]
 local L=K.V3 and K.V3.Ledger
 local led=L and L.Available() and L.Get(e.id)
 -- pinned: identity + reward summary
 local lines={}
 local where=s1 and ('Last seen '..tostring(P.Where(s1.zone or 'Unknown'))..S.Code('faint')..'  '..Kit.Age(s1.receivedAt)..' ago|r') or (d0.location and d0.location~='' and ('Last known '..tostring(P.Where(d0.location)))) or (S.Code('faint')..'No sighting reported|r')
 lines[#lines+1]=S.Code('faint')..'Reward|r  '..rewardText(d0.reward)..(led and ('   '..S.Code('faint')..'Pot|r '..L.Money(led.pledgedCopper)) or '')
 lines[#lines+1]=where
 view.card:SetWidthFit(pin.width)
 view.card:Set(P.Who(name),id,id and id.level,lines,{kicker='Bounty  -  '..status,name=K.Clean(P.Who(name),32)})
 pin:Place(view.card,view.card:GetHeight(),8)
 -- pinned: primary actions
 local B=view.btn
 B.sight:SetShown(active);B.claim:SetShown(active);B.reopen:SetShown(not active and manage)
 B.contribute:SetShown(active and led~=nil)
 if led==nil and active then B.contribute:SetShown(true);B.contribute:SetEnabledState(false,'The pot ledger is not available on this client.') else B.contribute:SetEnabledState(true) end
 local h=P.Flow({B.sight,B.claim,B.contribute,B.reopen},view.actions,pin.width,0,8)
 view.actions:SetHeight(h);pin:Place(view.actions,h,8)
 if state.contribute and active then pin:Place(view.contrib,76,8) else view.contrib:Hide() end
 view.tabs:SetWidth(pin.width);pin:Place(view.tabs,28,0)
 view.tabs:Update()
 view.pin:SetHeight(math.max(10,pin.y))
 anchorScroll(true)
 -- scrolling tab content
 local tab=state.tab or 'details'
 if tab=='details' then
  local t={}
  if d0.reason and d0.reason~='' then t[#t+1]='Reason: '..d0.reason end
  if d0.location and d0.location~='' then t[#t+1]='Posted location: '..tostring(P.Where(d0.location)) end
  if not e.details and not P.Concealed() then t[#t+1]=K.Clean(e.text,165) end
  t[#t+1]=S.Code('faint')..'Posted by '..P.Who(P.Short(e.author))..'  '..Kit.Age(e.created)..' ago|r'
  view.terms:Set(table.concat(t,'\n'));st:Place(view.terms,nil,10)
  local cl={}
  for who,at in pairs(e.claims or {}) do cl[#cl+1]=P.Who(P.Short(who))..S.Code('faint')..'  '..tostring(at)..'|r' end
  table.sort(cl)
  view.claims:Set(#cl>0 and (table.concat(cl,'\n')..'\n'..S.Code('faint')..'Claims are reports, not payment receipts.|r') or S.Code('faint')..'No claims yet.|r');st:Place(view.claims,nil,10)
  local MB=view.btn
  MB.edit:SetShown(active and manage);MB.complete:SetShown(active and manage);MB.cancel:SetShown(active and manage)
  MB.record:SetShown(true);MB.report:SetShown(true);MB.delete:SetShown(O().CanDelete(e))
  local mh=P.Flow({MB.edit,MB.complete,MB.cancel,MB.record,MB.report,MB.delete},view.manage,st.width,0,8)
  view.manage:SetHeight(mh)
  if (active and manage) or MB.delete:IsShown() then st:Place(view.manageHead,14,6) end
  st:Place(view.manage,mh,10)
 elseif tab=='sights' then
  local s={}
  for i,x in ipairs(e.sightings or {}) do
   if i>8 then s[#s+1]=S.Code('faint')..'+'..(#e.sightings-8)..' older|r';break end
   s[#s+1]=tostring(P.Where(x.zone))..(x.note~='' and (' - '..x.note) or '')..S.Code('faint')..'  '..P.Who(P.Short(x.who))..', '..Kit.Age(x.receivedAt)..' ago|r'
  end
  view.sightings:Set(#s>0 and table.concat(s,'\n') or S.Code('faint')..'No sightings yet. Report one with the button above.|r');st:Place(view.sightings,nil,10)
 elseif tab=='combat' then
  local ok,all=pcall(K.PersonalPvP.IntelligenceDossiers,name,KWCDB,Kit.StampEpoch)
  local rec
  if ok and type(all)=='table' then for _,x in ipairs(all) do if tostring(x.name):lower()==tostring(name):lower() then rec=x;break end end end
  local c={}
  if rec and rec.hasGuild then
   c[#c+1]='Guild reports: '..rec.kills..' kills, '..rec.noHonorBlows..' without honor, '..rec.deaths..' deaths'
   if rec.latest and rec.latest>0 then c[#c+1]=S.Code('faint')..'Last report '..Kit.Age(rec.latest)..' ago'..(rec.zone and (' in '..K.Clean(rec.zone,40)) or '')..'|r' end
  end
  if rec and rec.personal then c[#c+1]='Your encounters: '..rec.personal.kills..' kills, '..rec.personal.noHonorBlows..' without honor, '..rec.personal.deaths..' deaths' end
  view.combat:Set(#c>0 and table.concat(c,'\n') or S.Code('faint')..'No combat history recorded.|r');st:Place(view.combat,nil,10)
  view.btn.record:SetShown(true);view.manage:SetHeight(30)
  local mh=P.Flow({view.btn.record},view.manage,st.width,0,8)
  for _,k in ipairs({'edit','complete','cancel','report','delete'}) do view.btn[k]:Hide() end
  view.manage:SetHeight(mh);st:Place(view.manage,mh,10)
 else -- pot
  if led then
   local lines2={'Pledged '..coin(led.pledgedCopper)..S.Code('faint')..' (self-reported)|r',
    'Recorded paid '..coin(led.paidCopper)..S.Code('faint')..' (manual record)|r',
    'Outstanding '..coin(led.outstandingCopper)}
   for i,p in ipairs(led.pledges or {}) do if i<=8 then lines2[#lines2+1]=P.Short(p.member)..' pledged '..coin(p.amountCopper) end end
   for i,p in ipairs(led.payments or {}) do if i<=6 then lines2[#lines2+1]=S.Code('faint')..'Recorded payout to '..P.Short(p.claimant)..': |r'..coin(p.amountCopper) end end
   view.pot:Set(table.concat(lines2,'\n'));st:Place(view.pot,nil,10)
   local canPay=type(K.Operations.RecordBountyPayment)=='function' and status=='COMPLETED' and manage
   if canPay then st:Place(view.payAmount,52,6);st:Place(view.potWho,52,6);st:Actions({view.potPay},8) end
   st:Place(view.potNote,nil,10)
   -- Your cross-contract totals (read-only; self-reported pledges and manually recorded receipts, never verified transfers).
   local sum=K.Operations.MemberBountySummary and K.Operations.MemberBountySummary()
   if sum then
    view.mine:Set(table.concat({
     'Pledged '..coin(sum.pledgedCopper)..S.Code('faint')..'  ('..sum.pledgeCount..' contract'..(sum.pledgeCount==1 and '' or 's')..', self-reported)|r',
     '   Active '..coin(sum.activePledgedCopper)..'   Completed '..coin(sum.completedPledgedCopper),
     'Recorded payouts to you '..coin(sum.payoutReceiptCopper)..S.Code('faint')..'  ('..sum.payoutReceiptCount..' receipt'..(sum.payoutReceiptCount==1 and '' or 's')..', manual)|r',
     S.Code('faint')..'Pledges and receipts are typed in by guildmates. KWC does not verify or move any gold.|r'},'\n'))
    st:Place(view.mine,nil,10)
   end
  else view.pot:Set(S.Code('faint')..'The pot ledger is not available on this client.|r');st:Place(view.pot,nil,10) end
 end
end

-- Ledger actions (pledge / manual payment record).
local function potRefresh(msg) if msg then K.Say(msg) end W.Refresh(true);page:Update() end
function page.Pledge()
 local L=K.V3 and K.V3.Ledger;if not (L and state.selected) then return end
 local copper=L.Parse(view.contribAmount:Get())
 if copper==nil then view.contribAmount:Error('Enter an amount such as 25 or 1g 50s. Use 0 to withdraw.');return end
 local ok,res,reason=pcall(K.Operations.PledgeBounty,state.selected,copper,'')
 if not ok or res==false then view.contribAmount:Error(tostring((ok and reason) or 'Pledge was not accepted.'));return end
 view.contribAmount:Set('');state.contribute=false;potRefresh(copper==0 and 'Pledge withdrawn.' or 'Pledge recorded (self-reported).')
end
function page.Pay()
 local L=K.V3 and K.V3.Ledger;if not (L and state.selected) then return end
 local copper=L.Parse(view.payAmount:Get())
 local who=K.Clean(view.potWho:Get(),48)
 if not copper or copper<=0 then view.payAmount:Error('Enter the amount you paid.');return end
 if not who or who=='' then view.potWho:Error('Enter the claimant who was paid.');return end
 local ok,res,reason=pcall(K.Operations.RecordBountyPayment,state.selected,who,copper,'')
 if not ok or res==false then view.potWho:Error(tostring((ok and reason) or 'Payment record was not accepted.'));return end
 view.payAmount:Set('');view.potWho:Set('');potRefresh('Payment recorded manually. No gold was moved.')
end

------------------------------------------------------------------ compose / edit
local function buildForm(pane)
 local _,c=P.DrawerBody(pane)
 local w=330
 form.stack=P.Stack(c,w)
 form.head=P.DrawerHead(c,w)
 form.target=S.Field(c,'Target (enemy player)',w,36,'Character name')
 form.useTarget=S.Link(c,'Use my current target',function()
  local n=K.UI.GetBountyPlayerName('target')
  if n then form.target:Set(n) else form.target:Error('Target an enemy player first.') end
 end);form.useTarget.keepWidth=true
 form.location=S.Field(c,'Last known location',w,35,'Zone or landmark')
 form.reason=S.Field(c,'Reason',w,48,'Corpse camping lowbies')
 form.reward=S.Field(c,'Reward (optional)',w,25,'e.g. 50g')
 form.target.next,form.location.next,form.reason.next=form.location,form.reason,form.reward
 form.reward.edit:SetScript('OnEnterPressed',function(edit) edit:ClearFocus();form.submit:Click() end)
 form.submit=S.Button(c,'Post bounty','primary',nil,150,32);form.submit.keepWidth=true
 form.cancel=S.Button(c,'Cancel','ghost',function() state.mode='view';form.filled=false;page:Update() end,90,32);form.cancel.keepWidth=true
 form.note=S.Para(c,w,'faint',12)
 form.note:SetText('One active bounty per target. Posting syncs over the guild addon channel; nothing is posted in public chat.')
 form.submit:SetScript('OnClick',function()
  local t,loc,why,rew=form.target:Get(),form.location:Get(),form.reason:Get(),form.reward:Get()
  if t=='' then form.target:Error('Target name is required.');return end
  if t:find('[%c|;]') then form.target:Error('Use a plain character name.');return end
  if state.mode=='edit' then
   Kit.Safe(O().UpdateBounty,state.selected,t,loc,why,rew)
  else
   local text=t..(loc~='' and ' @ '..loc or '')..(why~='' and ' - '..why or '')..(rew~='' and ' | Reward: '..rew or '')
   local ok,id=O().AddBounty(text,{target=K.Clean(t,36),location=K.Clean(loc,35),reason=K.Clean(why,48),reward=K.Clean(rew,25)})
   if not ok then form.target:Error('Not posted - see chat for the reason.');return end
   state.selected=id
  end
  state.detail=true;state.mode='view';form.filled=false;W.Refresh(true);page:Update()
 end)
end
local function renderForm(e)
 local st=form.stack;st:Reset()
 local editing=state.mode=='edit' and e
 form.head:Set(editing and 'Edit bounty' or 'New bounty',editing and P.Who(P.Short(target(e))) or 'Put a price on their head')
 st:Place(form.head,nil,14)
 if not form.filled then
  local d=editing and e.details or {}
  -- Posting from the board needs one click: an enemy player you are targeting is filled in for you.
  local targeted
  if not editing and not state.prefill and K.UI and K.UI.GetBountyPlayerName then local okT,nameT=pcall(K.UI.GetBountyPlayerName,'target');if okT and type(nameT)=='string' and nameT~='' then targeted=nameT end end
  form.target:Set(d.target or state.prefill or targeted or '');form.location:Set(d.location or (editing and '' or P.HereZone()))
  form.reason:Set(d.reason or '');form.reward:Set(d.reward or '')
  state.prefill=nil;form.filled=true
 end
 st:Place(form.target,52,4);st:Place(form.useTarget,18,10)
 st:Place(form.location,52,8);st:Place(form.reason,52,8);st:Place(form.reward,52,16)
 form.submit:SetLabel(editing and 'Save changes' or 'Post bounty')
 st:Actions({form.submit,form.cancel},14);st:Place(form.note,nil,10)
end

------------------------------------------------------------------ sighting form
local function buildSight(pane)
 local _,c=P.DrawerBody(pane)
 local w=330
 sight.stack=P.Stack(c,w)
 sight.head=P.DrawerHead(c,w)
 sight.zone=S.Field(c,'Where did you see them?',w,38,'Zone')
 sight.note=S.Field(c,'Note (optional)',w,50,'Heading north with a friend')
 sight.zone.next=sight.note
 sight.submit=S.Button(c,'Send sighting','primary',function()
  local z=sight.zone:Get()
  if z=='' then sight.zone:Error('Location is required.');return end
  local ok,res=pcall(O().AddSighting,state.selected,z,sight.note:Get())
  if not ok then K.Say('Interface error: '..tostring(res));return end
  if res then state.mode='view';sight.filled=false;W.Refresh(true);page:Update() else sight.zone:Error('Not sent - see chat for the reason.') end
 end,150,32);sight.submit.keepWidth=true
 sight.cancel=S.Button(c,'Cancel','ghost',function() state.mode='view';sight.filled=false;page:Update() end,90,32);sight.cancel.keepWidth=true
end
local function renderSight(e)
 local st=sight.stack;st:Reset()
 sight.head:Set('Report sighting',e and P.Who(P.Short(target(e))) or '')
 st:Place(sight.head,nil,14)
 if not sight.filled then sight.zone:Set(state.sightZone or P.HereZone());sight.note:Set('');state.sightZone=nil;sight.filled=true end
 st:Place(sight.zone,52,8);st:Place(sight.note,52,16);st:Actions({sight.submit,sight.cancel})
end

------------------------------------------------------------------ page
function page.Build(self,host)
 -- New enemy evidence (target, mouseover, nameplate, kill or a guildmate's report) refreshes the visible board.
 if K.EnemyIdentity and hooksecurefunc and not K.EnemyIdentity.kwcUiHooked then
  K.EnemyIdentity.kwcUiHooked=true
  for _,fn in ipairs({'RememberUnit','RememberGUID','Remember'}) do
   if type(K.EnemyIdentity[fn])=='function' then hooksecurefunc(K.EnemyIdentity,fn,function() if W.IsShown() then W.Refresh() end end) end
  end
 end
 K.Operations.SelectedBountyID=function()return state.selected end
 self.host=host
 local left=CreateFrame('Frame',nil,host);board=left
 local right=CreateFrame('Frame',nil,host);drawer=right
 S.Art(right,'panel','BACKGROUND')
 back=S.Button(right,'Back to board','secondary',function()
  state.detail=false;state.more=false;state.mode='view';self:Update()
 end,132,26)
 back:SetPoint('TOPLEFT',12,-6)
 host:HookScript('OnSizeChanged',function() if self.ready then self:Update() end end)
 toolbar=P.Toolbar(left,{search=function(t) state.query=t;if list then list:ScrollTo(1) end;self:Update() end,searchHint='Search targets and zones',
  segments={{'ACTIVE','Active'},{'CLOSED','Closed'},{'ALL','All'},{'STANDINGS','Pledges'}},get=function() return state.filter end,
  set=function(v) state.filter=v;if list then list:ScrollTo(1) end;self:Update() end,segWidth=72,
  action='New bounty',onAction=function() state.mode='compose';form.filled=false;self:Update();form.target.edit:SetFocus() end,actionWidth=130})
 list=Kit.List(left,38,2,function(row) S.RowBuild(row)
  row.location=S.Text(row,'body','muted');row.location:SetPoint('RIGHT',row,'RIGHT',-85,0)
  row:HookScript('OnSizeChanged',layoutRow)
  row:SetScript('OnClick',function(r,btn) if btn=='RightButton' then return end;state.selected=r.item.id;state.detail=true;state.more=false;state.mode='view';self:Update() end)
  P.RightClickName(row,function(r) return r.item and target(r.item) end) end,fillRow)
 local heading=P.ListHeading(left,list,toolbar,'Target');page.heading=heading
 local zone=S.Text(heading,'kicker','paperText');zone:SetText('LAST LOCATION')
 local reward=S.Text(heading,'kicker','paperText');reward:SetText('REWARD')
 local function align(_,width)
  zone:ClearAllPoints();reward:ClearAllPoints()
  if page.standingMode then zone:Hide();reward:Hide();return end
  if width>=TABLE_WIDTH then
   local columns=columnsFor(width)
   local function head(text,column)
    if column then text:SetPoint('LEFT',heading,'LEFT',ICON_SPACE+column.x,0);text:Show() else text:Hide() end
   end
   head(reward,columns.reward);head(zone,columns.location)
  else
   reward:Hide()
   zone:SetPoint('LEFT',heading,'LEFT',width-99-math.floor((width-14)*.31),0)
   zone:SetShown(width>=400)
  end
 end
 heading:HookScript('OnSizeChanged',align);align(heading,heading:GetWidth());page.alignHeading=function() align(heading,heading:GetWidth()) end
 Kit.Paint(list.thumb,OWNER,'line','fill')
 list.empty=P.Hero(list,{art='heroBounty',headline='The board is clear',body='Post a bounty to mark an enemy. Right-click a player frame and choose the bounty option where your client supports it.',
  action='Post a bounty',onAction=function() state.mode='compose';form.filled=false;self:Update();form.target.edit:SetFocus() end})
 list.empty:SetAllPoints(list)
 slist=Kit.List(left,38,2,function(row) S.RowBuild(row) end,fillStanding)
 slist:SetAllPoints(list);Kit.Paint(slist.thumb,OWNER,'line','fill');slist:Hide()
 slist.empty=S.Empty(slist,'No pledges yet','',300);slist.empty:SetAllPoints(slist)
 for _,x in ipairs({view,form,sight}) do x.pane=CreateFrame('Frame',nil,right);x.pane:SetPoint('TOPLEFT',right,'TOPLEFT',0,-36);x.pane:SetPoint('BOTTOMRIGHT',right,'BOTTOMRIGHT') end
 buildView(view.pane);buildForm(form.pane);buildSight(sight.pane);self.ready=true
end
function page.OnShow(self,arg)
 -- Leaving and returning keeps the selection, the open dossier tab and any form in progress.
 if type(arg)=='table' then state.more=false;if not arg.compose then state.mode='view' end end
 if type(arg)=='table' then
  if arg.compose then state.mode='compose';form.filled=false;state.prefill=arg.target end
  if arg.select then state.detail=true;state.selected=arg.select;state.filter='ALL';state.mode=arg.sighting and 'sight' or 'view';state.sightZone=arg.sighting;sight.filled=false end
 end
 if toolbar and toolbar.seg then toolbar.seg:Update() end
end
function page.Update(self)
 if not self.ready then return end
 local width=self.host:GetWidth()
 if state.filter=='STANDINGS' then
  -- Guild-wide standings take the whole board; the contract dossier returns with any other filter.
  local data,reason=standings()
  board:ClearAllPoints();board:SetPoint('TOPLEFT');board:SetPoint('BOTTOMRIGHT',self.host,'BOTTOMRIGHT')
  board:Show();drawer:Hide();back:Hide()
  list:Hide();slist:Show();list.empty:Hide()
  page.standingMode=true;page.heading.label:SetText('GUILD PLEDGES AND MANUAL PAYOUT RECORDS');page.heading.range:SetText('')
  page.alignHeading()
  slist.empty:Set(reason and 'Standings unavailable' or (state.query~='' and 'No matching members' or 'No pledges yet'),
   reason or (state.query~='' and 'No guildmate with a recorded pledge or payout matches this search.' or 'Pledges and manual payout records from current guildmates appear here.'))
  slist:SetData(data)
  slist.empty:SetShown(#data==0)
  self.standing={total=#data,reason=reason}
  return
 end
 slist:Hide();list:Show()
 if page.standingMode then
  page.standingMode=nil;page.heading.label:SetText('TARGET')
  page.alignHeading()
 end
 local rows=entries()
 -- List and dossier side by side whenever the window is wide enough; no extra click to open the dossier.
 local showDetail=state.detail or state.mode~='view' or (width>=860 and #rows>0)
 -- Side by side from the default window size up.
 local split=showDetail and width>=860
 board:ClearAllPoints();board:SetPoint('TOPLEFT')
 drawer:ClearAllPoints();drawer:SetPoint('TOPRIGHT');drawer:SetPoint('BOTTOMRIGHT')
 drawer:SetWidth(math.max(1,split and math.floor(Kit.Clamp(width*.40,320,460)) or width))
 if split then board:SetPoint('BOTTOMRIGHT',drawer,'BOTTOMLEFT',-12,0)
 else board:SetPoint('BOTTOMRIGHT',self.host,'BOTTOMRIGHT') end
 board:SetShown(not showDetail or split);drawer:SetShown(showDetail);back:SetShown(not split)
 for _,component in ipairs({view,form,sight}) do
  component.stack.width=math.max(1,drawer:GetWidth()-48)
  if component.pinStack then component.pinStack.width=component.stack.width end
  component.head.title:SetWidth(component.stack.width)
 end
 if state.mode=='view' and not state.selected and rows[1] then state.selected=rows[1].id end
 if state.query~='' or state.filter~='ACTIVE' then list.empty:Set('No matching contracts','Clear the search or choose All to see every contract.')
 else list.empty:Set('The board is clear','Post a bounty to mark an enemy. Right-click a player frame and choose the bounty option where your client supports it.') end
 list:SetData(rows)
 local e=state.selected and find(state.selected)
 view.pane:SetShown(state.mode=='view');form.pane:SetShown(state.mode=='compose' or state.mode=='edit');sight.pane:SetShown(state.mode=='sight')
 if not showDetail then return end
 if state.mode=='view' then renderView(e)
 elseif state.mode=='sight' then if not e then state.mode='view';return self:Update() end;renderSight(e)
 else renderForm(state.mode=='edit' and e or nil) end
end
function page.Badge()
 local n=0;for _,e in ipairs(KWCDB and KWCDB.bounties or {}) do if (e.status or 'ACTIVE')=='ACTIVE' then n=n+1 end end;return n
end
W.Register(page)
function page.ViewParts() view.listRef=list;return view end -- read-only access for focused tests
