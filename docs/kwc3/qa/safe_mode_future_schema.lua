-- Future-schema safe mode: a schemaVersion newer than the client must stay byte-identical.
-- Run from the repo root: lua5.1 docs/kwc3/qa/safe_mode_future_schema.lua
local H=dofile('tests/harness/wow.lua')
local function ser(v,seen) seen=seen or {} if type(v)~='table' then return tostring(v) end
 if seen[v] then return '<cyc>' end seen[v]=true local k={} for key in pairs(v) do k[#k+1]=key end
 table.sort(k,function(a,b) return tostring(a)<tostring(b) end)
 local o={} for _,key in ipairs(k) do o[#o+1]=tostring(key)..'='..ser(v[key],seen) end return '{'..table.concat(o,',')..'}' end
-- B: future schema must stay untouched while peers talk and events fire
do local w=H.World() w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'}) w:AddMember({name='Bo Peer',rank=3,guid='Player-1-0000000B'})
 local future={schemaVersion=99,settings={sentinel='leave'},ops={{id='untouched'}},pvp={},bounties={}}
 local a=w:Client('Ash Ember',{saved={KWCDB=future}});local b=w:Client('Bo Peer',{})
 w:LoadAddon(a,'KeepersWarCommand');w:LoadAddon(b,'KeepersWarCommand')
 w:Login(a);w:Login(b);w:Advance(1)
 local before=ser(a.env.KWCDB)
 for _,ev in ipairs({'PLAYER_PVP_KILLS_CHANGED','HONOR_XP_UPDATE','PLAYER_DEAD','ZONE_CHANGED_NEW_AREA'}) do w:Fire(a,ev) end
 w:Advance(180,5)
 local after=ser(a.env.KWCDB)
 H.Check('future-schema root unchanged after events and 180s of peer traffic',before==after,#after-#before..' bytes changed')
 H.Check('no Lua errors in safe mode',#a.errors==0,tostring(a.errors[1])) end
os.exit(H.Summary('safe_mode_future_schema') and 0 or 1)
