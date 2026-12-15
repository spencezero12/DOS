local H=dofile("tests/mocks.lua")
local damage,down=true,false
http={get=function(opts)
    local path=assert(opts.url:match("^https://raw%.githubusercontent%.com/spencezero12/DOS/%x+/(.+)$"))
    if down and path=="startup.lua" then return nil,"Request interrupted",H.response("",404) end
    local data=H.file(path)
    if damage and path=="startup.lua" then data=data.."-- altered" end
    return H.response(data)
end}
local install=assert(loadfile("install.lua"))
local ok,why=pcall(install)
assert(not ok and tostring(why):find("integrity failure",1,true),tostring(why))
assert(not fs.exists("/dos"))
damage,down=false,true
assert(not pcall(install) and not fs.exists("/dos"))
down=false
H.input={"miko","en","sam","example1","example1","example2","example2","y"}
install()
assert(H.reboots==1 and fs.exists("/dos/.system/src/apps/image.lua"))
H.report("PASS pinned installer, modified payload and network interruption")
