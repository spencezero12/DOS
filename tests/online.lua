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
local disk=H.disk
assert(not fs.exists("dos/.system/src/graphics"))
local revision=assert(disk["dos/.system/revision"])
local get=http.get
local broken=true
http.get=function(o)
    if o.url:find("develop/install.lua",1,true) then return H.response(H.file("install.lua")) end
    if broken and o.url:find("src/graphics/dpx.lua",1,true) then return H.response("corrupt") end
    return get(o)
end
local function boot(input)
    H.input=input
    assert(loadfile("/startup.lua"))()
    assert(#H.input==0,table.concat(H.printed,"\n"))
    return assert(H.ctx)
end
local D=boot({"sam","example2","echo file > goal","sudo apt update","example2","sudo apt install dde","example2","sudo craftos","example2"})
assert(not D.has("dpx") and not D.has("dde") and table.concat(H.printed):find("Module integrity error",1,true))
broken=false
D=boot({"sam","example2","sudo apt install dde das dos-discord dos-media-player","example2",
    "sudo apt install dos-desktop-full","example2","dos-update check","sudo craftos","example2"})
assert(D.has("dos-desktop-full") and D.has("das") and D.has("dos-discord"),table.concat(H.printed,"\n"))
assert(table.concat(H.printed):find("Already current",1,true))
H.report("PASS on-demand module rejection, individual packages, full desktop and version check. Bytes",H.used())
disk["dos/.system/revision"]=("0"):rep(40)
damage=true
D=boot({"sam","example2","sudo dos-update","example2","y","sudo craftos","example2"})
assert(not D.upgrade and D.exit=="craftos" and table.concat(H.printed):find("Update integrity failure",1,true))
damage=false
disk["dos/usr/share/dpx.lua"]="damaged"
local shadow=disk["dos/etc/shadow"]
broken=true
D=boot({"sam","example2","sudo dos-update","example2","y","y"})
assert(not fs.exists("dos-stage") and disk["dos/.system/revision"]~=revision and H.reboots==1)
broken=false
D=boot({"sam","example2","sudo dos-update","example2","y","y"})
assert(H.reboots==2 and D.exit=="update" and disk["dos/.system/revision"]==revision,table.concat(H.printed,"\n"))
assert(disk["dos/etc/shadow"]==shadow and disk["dos/home/sam/goal"]=="file\n")
assert(disk["dos/usr/share/dpx.lua"]==H.file("src/graphics/dpx.lua"))
local backup
for k in pairs(disk) do if k:match("^dos%-backup%-%d+$") then backup=k end end
assert(backup and disk[backup.."/etc/shadow"]==shadow)
D=boot({"sam","example2","sudo craftos","example2"})
assert(D.has("dos-desktop-full") and D.ext("dpx").convert)
H.report("PASS dos-update in DSH, tamper rejection, module refresh, backup, reboot, user files, accounts and packages")
-- Retain all three backups when testing media changes on a larger virtual disk.
H.free=2000000
H.input={"y"}
assert(loadfile("dist/dos-offline.lua"))("update")
D=boot({"sam","example2","dos-update check","sudo craftos","example2"})
assert(D.packages.list().dpx.Bundled and not disk["dos/usr/share/dpx.lua"])
assert(D.fs.read(D.admin,"/usr/share/dpx.lua")==H.file("src/graphics/dpx.lua"))
D.packages.apply("remove",{"dos-desktop-full","dde","das","dos-discord","dos-media-player"})
D.packages.apply("autoremove",{})
assert(not D.has("dpx") and not D.fs.exists(D.admin,"/usr/share/dpx.lua"))
assert(disk["dos/.system/src/graphics/dpx.lua"])
D.packages.update()
D.packages.apply("install",{"dos-desktop-full"})
assert(D.ext("dpx").convert and D.packages.list().dpx.Bundled)
H.input={"y"}
install("update")
D=boot({"sam","example2","sudo craftos","example2"})
assert(not D.packages.list().dpx.Bundled and disk["dos/usr/share/dpx.lua"]==H.file("src/graphics/dpx.lua"))
assert(not disk["dos/.system/src/graphics/dpx.lua"] and D.ext("dpx").convert)
H.report("PASS online to offline update, removal, reinstall without network payloads and return to online layout")
