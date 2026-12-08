-- Recovery cursors must reach pages beyond the former 20-page wrap.
local H=dofile('tests/harness/wow.lua')
local w=H.World({now=1795000000,guildName='Keepers of Trogdor'})
w:AddMember({name='Ash Ember',rank=1,guid='Player-1-0000000A'})
w:AddMember({name='Grom Warcry',rank=3,guid='Player-1-0000000B'})
local function boot(name)
 local c=w:Client(name)
 w:LoadAddon(c,'KeepersWarCommand')
 c.env.KWCDB.settings=c.env.KWCDB.settings or {}
 c.env.KWCDB.settings.autoGuildSync=false
 w:Login(c)
 return c
end
local officer,requester=boot('Ash Ember'),boot('Grom Warcry')
local requestedPages={}
officer.env.KWC.Sync.RegisterRecoveryDataset('PG',function(page)
 requestedPages[#requestedPages+1]=page
 return {}
end,function() return true end)

local ok=true
for i=0,21 do
 if i>0 then w:Advance(31) end -- clear both the requester and officer recovery cooldowns
 ok=requester.env.KWC.Sync.Request(true) and ok
 w:Advance(4)
end
local saw20,saw21=false,false
for _,page in ipairs(requestedPages) do
 if page==20 then saw20=true elseif page==21 then saw21=true end
end
H.Check('recovery requests continue beyond twenty pages',ok and saw20 and saw21,
 'requested page 20='..tostring(saw20)..' page 21='..tostring(saw21))
H.Check('pagination remains bounded to the 1,200-member recovery envelope',
 requestedPages[#requestedPages]==21 and #requestedPages==22,
 'count='..#requestedPages..' last='..tostring(requestedPages[#requestedPages]))
H.Check('pagination fixture has no client errors',#officer.errors==0 and #requester.errors==0,
 tostring(officer.errors[1] or requester.errors[1]))
os.exit(H.Summary('guild_sync_recovery_pagination') and 0 or 1)
