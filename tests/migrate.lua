-- Optional local regression. Supply a trusted, archived dev.1 offline installer.
-- The archived Lua script runs as code in the host test interpreter.
local H=dofile("tests/mocks.lua")
local legacy=H.file(assert(arg[1],"Specify a previously reviewed dev.1 bundle"))
local disk=H.disk
disk["startup.lua"]="-- foreign startup marker\n"
disk["other"]="foreign"
disk["old-media.lua"]=legacy
H.input={"miko","es","sam","example1","example1","example2","example2","y"}
assert(load(legacy,"@dev1","t",_ENV))()
local function boots(t)
    H.input=t
    assert(loadfile("/startup.lua"))()
    assert(H.ctx.exit=="craftos" and #H.input==0,table.concat(H.printed,"\n"))
    return H.ctx
end
local before=boots({"sam","example2","echo hi > work","sudo apt update","example2","sudo apt install hello","example2","sudo craftos","example2"})
assert(before.version=="1.0.0-dev.1")
local shadow=disk["dos/etc/shadow"]
local base="https://raw.githubusercontent.com/spencezero12/DOS/"
local offline=arg[2]=="offline"
if not offline then
    http={get=function(opts)
        assert(opts.url:sub(1,#base)==base)
        return H.response(H.file((assert(opts.url:sub(#base+1):match("^%x+/(.+)$")))))
    end}
end
disk["next.lua"]=H.file(offline and "dist/dos-offline.lua" or "install.lua")
local install=assert(loadfile("/next.lua"))
H.input={"n"}
install("update")
assert(H.reboots==1 and disk["dos/etc/shadow"]==shadow)
H.input={"y"}
install("update")
assert(H.reboots==2 and disk["dos/etc/shadow"]==shadow and disk["dos/home/sam/work"]=="hi\n")
assert(disk["other"]=="foreign" and disk["dos/.startup-original"]=="-- foreign startup marker\n")
local after=boots({"sam","example2","sudo apt update","example2","sudo apt install dos-desktop-full","example2",
    "dde --autostart on","dde --autostart off","sudo craftos","example2"})
assert(after.has("dos-desktop-full") and after.has("hello") and after.version=="1.0.0-dev.3",table.concat(H.printed,"\n"))
assert(not after.preferences({u=after.users.users.sam,cwd="/home/sam"}).autostart)
H.report("PASS dev.1 to dev.3, cancellation, migration, shadow, user file, previous startup, packages and autostart",offline and "offline" or "online",H.used())
