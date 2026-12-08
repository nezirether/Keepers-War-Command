-- Protected (secret) chat values must be skipped before any string operation; ordinary chat still works.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Grom Warcry',rank=5,guid='Player-1-0000000B'})
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Grom Warcry');w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(5)
local K=c.env.KWC
-- A secret string: a table-backed userdata stand-in whose string methods fail like a protected value.
local SECRET=setmetatable({},{__index=function() error('attempt to index a secret string value') end,__tostring=function() error('secret') end})
c.env.issecretvalue=function(v) return v==SECRET end
local say={}
local realSay=K.Say;K.Say=function(m) say[#say+1]=tostring(m) end
c.env.KWCDB.pendingGuildReport=nil
local before=#c.errors
w:Fire(c,'CHAT_MSG_GUILD',SECRET,'Ash Ember')
w:Fire(c,'CHAT_MSG_GUILD','!cta',SECRET)
w:Fire(c,'CHAT_MSG_COMBAT_HONOR_GAIN',SECRET)
w:Fire(c,'CHAT_MSG_ADDON','KWC3',SECRET,'GUILD','Ash Ember')
local errs={};for _,s in ipairs(say) do if s:find('error',1,true) then errs[#errs+1]=s end end
H.Check('secret chat values raise no handler errors',#errs==0 and #c.errors==before,errs[1] or tostring(c.errors[#c.errors]))
H.Check('secret guild chat does not create a report',c.env.KWCDB.pendingGuildReport==nil)
-- Ordinary chat keeps working.
w:Fire(c,'CHAT_MSG_GUILD','!cta','Ash Ember')
H.Check('ordinary guild !cta request is still processed',c.env.KWCDB.pendingGuildReport=='CTA')
-- Handler-level guard even if the central filter were bypassed.
c.env.KWCDB.pendingGuildReport=nil
local listeners=K.listeners.CHAT_MSG_GUILD
local ok=pcall(listeners[1],SECRET,'Ash Ember')
H.Check('the guild query handler itself rejects secret input',ok and c.env.KWCDB.pendingGuildReport==nil)
K.Say=realSay
os.exit(H.Summary('chat_secret_values') and 0 or 1)
