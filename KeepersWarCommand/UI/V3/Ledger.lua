-- KWC 3.0 bounty pot and payment panel, bound to the Codex ledger contract
-- (issue #15 comment 7446619727): K.Operations.BountyLedger(id),
-- PledgeBounty(id,copper,note), RecordBountyPayment(id,claimant,copper,note).
-- Everything is self-reported or manually recorded: there is no escrow and no
-- automatic currency transfer, and the UI says so. Hidden until the engine exists.
local K=KWC
local V=K.V3 or {};K.V3=V
local D=K.Design
local W=D.Widgets
local Sh,Pg=V.Shell,V.Pages
local L={};V.Ledger=L

function L.Available()
 local O=K.Operations
 return O~=nil and type(O.BountyLedger)=='function' and type(O.PledgeBounty)=='function'
end

-- copper integer -> "12g 5s 3c" (omits zero parts; "0g" when empty).
function L.Money(copper)
 copper=math.max(0,math.floor(tonumber(copper) or 0))
 local g,s,c=math.floor(copper/10000),math.floor(copper%10000/100),copper%100
 local out={}
 if g>0 then out[#out+1]=g..'g' end
 if s>0 then out[#out+1]=s..'s' end
 if c>0 then out[#out+1]=c..'c' end
 return #out>0 and table.concat(out,' ') or '0g'
end
-- "12", "12g", "12.5", "1g 50s" -> copper, nil when unreadable or negative.
function L.Parse(text)
 text=tostring(text or ''):lower():gsub('%s+',' '):gsub('^ ',''):gsub(' $','')
 if text=='' then return nil end
 local plain=text:match('^(%d+%.?%d*)g?$')
 if plain then return math.floor(tonumber(plain)*10000+0.5) end
 local total,any=0,false
 for n,u in text:gmatch('(%d+)%s*([gsc])') do
  n=tonumber(n);any=true
  total=total+(u=='g' and n*10000 or u=='s' and n*100 or n)
 end
 if any and not text:gsub('%d+%s*[gsc]',''):find('%S') then return total end
end

function L.Get(id)
 if not L.Available() then return nil end
 local ok,res=pcall(K.Operations.BountyLedger,id)
 if ok and type(res)=='table' then return res end
end

function L.Build(board)
 local host=board.host
 local f=CreateFrame('Frame',nil,host);f:SetSize(420,380);f:SetPoint('CENTER',host,'CENTER',0,0);f:SetFrameLevel(host:GetFrameLevel()+30)
 f.bg=W.fill(f,'panel','BACKGROUND');f.bg:SetAllPoints(f)
 f.edge=W.fill(f,'gold','BORDER');f.edge:SetPoint('TOPLEFT');f.edge:SetPoint('TOPRIGHT');f.edge:SetHeight(2)
 f.title=W.text(f,D.type.section,'gold','display');f.title:SetPoint('TOPLEFT',f,'TOPLEFT',16,-14);f.title:SetWidth(388);f.title:SetJustifyH('LEFT')
 f.note=W.text(f,D.type.kicker,'faint','narrow');f.note:SetPoint('TOPLEFT',f.title,'BOTTOMLEFT',0,-3);f.note:SetText('SELF-REPORTED AND MANUALLY RECORDED. NO ESCROW OR GOLD TRANSFER.')
 f.totals={}
 for i,label in ipairs({'PLEDGED','PAID','OUTSTANDING'}) do
  local t={value=W.text(f,D.type.number,'text','display'),label=W.text(f,D.type.kicker,'faint','narrow')}
  t.value:SetPoint('TOPLEFT',f,'TOPLEFT',16+(i-1)*130,-58);t.label:SetPoint('TOPLEFT',t.value,'BOTTOMLEFT',0,-2);t.label:SetText(label);f.totals[i]=t
 end
 f.body=W.text(f,D.type.small,'text','body');f.body:SetPoint('TOPLEFT',f,'TOPLEFT',16,-108);f.body:SetWidth(388);f.body:SetJustifyH('LEFT')
 f.amount=Pg.input(f,110,12);f.amount:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',16,92)
 f.amountLabel=W.text(f,D.type.kicker,'faint','narrow');f.amountLabel:SetPoint('BOTTOMLEFT',f.amount,'TOPLEFT',0,2);f.amountLabel:SetText('AMOUNT (E.G. 25 OR 1G 50S)')
 f.pledge=Pg.button(f,'Set my pledge',130,'primary',function() L.Pledge(board) end);f.pledge:SetPoint('LEFT',f.amount,'RIGHT',8,0)
 f.claimant=Pg.input(f,150,36);f.claimant:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',16,40)
 f.claimantLabel=W.text(f,D.type.kicker,'faint','narrow');f.claimantLabel:SetPoint('BOTTOMLEFT',f.claimant,'TOPLEFT',0,2);f.claimantLabel:SetText('CLAIMANT (PAYMENT RECEIPT)')
 f.pay=Pg.button(f,'Record payment',130,nil,function() L.Pay(board) end);f.pay:SetPoint('LEFT',f.claimant,'RIGHT',8,0)
 f.msg=W.text(f,D.type.small,'warn','body');f.msg:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',16,14);f.msg:SetWidth(280);f.msg:SetJustifyH('LEFT')
 f.close=Pg.button(f,'Close',80,nil,function() f:Hide() end);f.close:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-16,10)
 f:Hide()
 board.ledger=f
 function board.OpenLedger(self)
  if not self.selected then return end
  f.bountyId=self.selected.id;f.target=self.selected.target;f.status=self.selected.status
  f.amount:SetText('');f.claimant:SetText('');f.msg:SetText('');f:Show();L.Refresh(board)
 end
end

function L.Refresh(board)
 local f=board.ledger;if not f or not f:IsShown() then return end
 local led=L.Get(f.bountyId)
 f.title:SetText('Pot: '..tostring(f.target or '?'))
 if not led then f.body:SetText('The ledger for this bounty is unavailable.');for _,t in ipairs(f.totals) do t.value:SetText('—') end;return end
 f.totals[1].value:SetText(L.Money(led.pledgedCopper));f.totals[2].value:SetText(L.Money(led.paidCopper));f.totals[3].value:SetText(L.Money(led.outstandingCopper))
 local lines={}
 lines[#lines+1]='Pledges ('..#(led.pledges or {})..')'
 for i,p in ipairs(led.pledges or {}) do if i<=4 then lines[#lines+1]='  '..tostring(p.member)..': '..L.Money(p.amountCopper)..(p.note and p.note~='' and (' - '..p.note) or '') end end
 if #(led.pledges or {})==0 then lines[#lines+1]='  none yet' end
 lines[#lines+1]='Recorded payments ('..#(led.payments or {})..')'
 for i,p in ipairs(led.payments or {}) do if i<=3 then lines[#lines+1]='  '..tostring(p.claimant)..': '..L.Money(p.amountCopper)..' (recorded by '..tostring(p.recordedBy)..')' end end
 if #(led.payments or {})==0 then lines[#lines+1]='  none recorded' end
 f.body:SetText(table.concat(lines,'\n'))
 local O=K.Operations
 local canPay=type(O.RecordBountyPayment)=='function' and f.status=='completed' and ((K.IsOfficer and K.IsOfficer()) or (board.selected and board.selected.author and UnitName and tostring(board.selected.author):lower():find(tostring(UnitName('player')):lower(),1,true)~=nil))
 f.claimant:SetShown(canPay and true or false);f.claimantLabel:SetShown(canPay and true or false);f.pay:SetShown(canPay and true or false)
 f.pledge:SetShown(f.status=='active')
 f.state={pledged=led.pledgedCopper,paid=led.paidCopper,outstanding=led.outstandingCopper,canPay=canPay and true or false}
end

function L.Pledge(board)
 local f=board.ledger
 local copper=L.Parse(f.amount:GetText())
 if copper==nil then f.msg:SetText('Enter an amount such as 25 or 1g 50s. Use 0 to withdraw your pledge.');return end
 local ok,res,reason=pcall(K.Operations.PledgeBounty,f.bountyId,copper,'')
 if not ok or res==false then f.msg:SetText(tostring((ok and reason) or 'Pledge was not accepted.')) else f.msg:SetText(copper==0 and 'Pledge withdrawn.' or 'Pledge recorded (self-reported).') end
 Sh.Refresh(true);L.Refresh(board)
end

function L.Pay(board)
 local f=board.ledger
 local copper=L.Parse(f.amount:GetText())
 local who=K.Clean and K.Clean(f.claimant:GetText(),48) or f.claimant:GetText()
 if not copper or copper<=0 then f.msg:SetText('Enter the amount you paid.');return end
 if not who or who=='' then f.msg:SetText('Enter the claimant who was paid.');return end
 local ok,res,reason=pcall(K.Operations.RecordBountyPayment,f.bountyId,who,copper,'')
 if not ok or res==false then f.msg:SetText(tostring((ok and reason) or 'Payment record was not accepted.')) else f.msg:SetText('Payment recorded manually. No gold was moved.') end
 Sh.Refresh(true);L.Refresh(board)
end
