-- Dev.18: compact Alerts cards and the Settings tutorial card. Every alert
-- control stays present, separate and wired to the same settings.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=1,guid='Player-1-0000000B'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');c.env.UIParent:SetSize(1920,1080);w:Login(c);w:Advance(8)
local K=c.env.KWC;local W=K.WarRoom2
local function visible(o) while o do if not o:IsShown() then return false end;o=o.parent end;return true end
local function find(label) for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and o:GetText()==label and visible(o) then return o end end end
local function button(label) for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o.text and o.text.GetText and o.text:GetText()==label and o.scripts.OnClick then return o end end end
W.Show('alerts');w:Advance(2)
local page=W.pages.alerts
H.Check('Alerts builds without errors',#c.errors==0,c.errors[1])
local labels={'All alert sounds','PvP celebrations','Reduced motion','Popup','Smart Mode (quiet during big fights)','Hide while I am in combat','Report my own deaths to the guild',
 'Share my kills with the guild','Also pop up killing blows that earn no honor','Friendly test mode (match allies for testing)','Chat line for calls received from older clients',
 'New listings in my level range','Invitations from listing leaders','Seconds on screen (3-30)','Alert size (50-200%)','Opacity (25-100%)'}
local missing={}
for _,label in ipairs(labels) do local found=find(label) or find(label:upper());if not found then missing[#missing+1]=label end end
H.Check('every alert control is still on the page',#missing==0,table.concat(missing,', '))
H.Check('sharing kills and no-honor popups sit under separate headings',find('WHAT YOU SHARE')~=nil and find('WHICH KILLS POP UP')~=nil)
local share=button('Preview')
H.Check('previews remain available',share~=nil and button('Unlock all')~=nil and button('Save & lock all')~=nil)
-- The share switch and the kill mode switch still change only their own setting.
local function toggle(label)
 for _,o in ipairs(c.allWidgets) do if o.kind=='Button' and o.track and o.text and o.text:GetText()==label then o.scripts.OnClick(o);return o end end
end
local before={mode=K.WorldPvPKills.KillMode(),share=c.env.KWCDB.settings.pvpKillBroadcast}
toggle('Share my kills with the guild')
H.Check('sharing changes without touching the popup mode',c.env.KWCDB.settings.pvpKillBroadcast~=before.share and K.WorldPvPKills.KillMode()==before.mode)
local shared=c.env.KWCDB.settings.pvpKillBroadcast
toggle('Also pop up killing blows that earn no honor')
H.Check('popup mode changes without touching sharing',K.WorldPvPKills.KillMode()~=before.mode and c.env.KWCDB.settings.pvpKillBroadcast==shared)

-- Layout: wide cards put numbers beside switches, narrow cards stack them.
local function cardFor(title) for _,card in ipairs(page.cards) do if card.def and card.def.title==title then return card end end end
local card=cardFor('Enemy slain')
local function layout(width)
 local stack=K.WarRoomPages.Stack(card.body,width,true);card:LayoutBody(stack);return stack.y
end
local wide=layout(424)
local _,_,_,fx,fy=card.duration:GetPoint()
local _,_,_,_,sy=card.sw[1]:GetPoint()
H.Check('wide card: numbers beside the switches',fx==424-170 and math.abs(fy-sy)<2 and card.sw[1]:GetWidth()<=fx-12,fx)
H.Check('wide card: numbers stay inside the card',fx+card.duration:GetWidth()<=424)
local narrow=layout(320)
_,_,_,fx,fy=card.duration:GetPoint();_,_,_,_,sy=card.sw[#card.sw]:GetPoint()
H.Check('narrow card: numbers stack below the switches',fx==0 and fy<sy and narrow>wide,narrow..' '..wide)
local _,_,_,_,ay=card.actions:GetPoint()
H.Check('actions follow the numbers',ay<fy)
local status=page.status
local stack=K.WarRoomPages.Stack(status.body,880,true);status:LayoutBody(stack)
local ax,bx=select(4,page.celebrationControls[1]:GetPoint()),select(4,page.celebrationControls[2]:GetPoint())
H.Check('celebration options use two columns when wide',ax==0 and bx>0 and bx+page.celebrationControls[2]:GetWidth()<=880,bx)

W.Show('settings');w:Advance(1)
H.Check('Settings keeps tutorial, scale, season switch, sharing and addon checker',find('Launch Tutorial')~=nil and find('WINDOW SCALE')~=nil and find('Winter Veil decorations')~=nil
 and find('Share Guild Records and death counts')~=nil and find('Check online guildmates')~=nil,c.errors[1])
H.Check('Settings makes no health claim',(function() for _,o in ipairs(c.allWidgets) do if o.kind=='FontString' and (o:GetText() or ''):lower():find('healthy',1,true) then return false end end;return true end)())
for _,case in ipairs({{900,560},{1180,760},{1600,960}}) do
 W.Show('alerts');W.Frame():SetSize(case[1],case[2]);W.FitWindow();w:Advance(0.5);page:Layout();W.Show('settings');w:Advance(0.5)
 H.Check(('Alerts and Settings run at %dx%d'):format(case[1],case[2]),#c.errors==0,table.concat(c.errors,'|'))
end
os.exit(H.Summary('pages_dev18') and 0 or 1)
