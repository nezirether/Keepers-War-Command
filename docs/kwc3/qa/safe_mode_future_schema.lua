local H=dofile('tests/harness/wow.lua')
local function ser(v,seen) seen=seen or {} if type(v)~='table' then return tostring(v) end
 if seen[v] then return '<cyc>' end seen[v]=true local k={} for key in pairs(v) do k[#k+1]=key end
 table.sort(k,function(a,b) return tostring(a)<tostring(b) end)
 local o={} for _,key in ipairs(k) do o[#o+1]=tostring(key)..'='..ser(v[key],seen) end return '{'..table.concat(o,',')..'}' end
