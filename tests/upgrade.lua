-- Supply the trusted archived dev.2 bundle. Only HTTP transport is replaced.
local H=dofile("tests/mocks.lua")
local disk=H.disk
local bundle=H.file(assert(arg[1],"Specify a reviewed dev.2 bundle"))
disk["media.lua"]=bundle
H.input={"miko","es","sam","example1","example1","example2","example2","y"}
assert(load(bundle,"@dev2","t",_ENV))()
local function boot(commands)
    H.input=commands
    assert(loadfile("/startup.lua"))()
    assert(#H.input==0,table.concat(H.printed,"\n"))
    local transcript=table.concat(H.printed,"\n")
    assert(not transcript:find("dsh: ",1,true),transcript)
    return H.ctx
end
local old=boot({"sam","example2","sudo apt update","example2","sudo apt install dos-desktop-full hello","example2",
    "echo hi > note","dde --autostart off","sudo craftos","example2"})
local account,settings=disk["dos/etc/shadow"],disk["dos/home/sam/.dde"]
assert(old.version=="1.0.0-dev.2" and old.has("dos-desktop-full") and old.has("hello") and account and settings,table.concat(H.printed,"\n"))
local root="https://raw.githubusercontent.com/spencezero12/DOS/"
local pin=assert(H.file("install.lua"):match('local revision="(%x+)"'))
local function source(opts)
    assert(opts.url:sub(1,#root)==root)
    local branch,path=opts.url:sub(#root+1):match("^([^/]+)/(.+)$")
    assert((branch=="develop" and path=="install.lua") or branch==pin)
    return H.response(H.file(path))
end
http={get=source}
H.report("Before upgrade",H.used())
boot({"sam","example2","dos-update check","sudo dos-update","example2","y","y"})
assert(H.reboots==2,table.concat(H.printed,"\n"))
local function preserved()
    assert(disk["dos/etc/shadow"]==account and disk["dos/home/sam/note"]=="hi\n" and disk["dos/home/sam/.dde"]==settings)
end
preserved()
local after=boot({"sam","example2","sudo apt update","example2","sudo apt upgrade","example2","sudo craftos","example2"})
preserved()
assert(after.version=="1.0.0-dev.3" and after.has("dos-desktop-full") and after.has("hello"),table.concat(H.printed,"\n"))
assert(after.fs.read(after.admin,"/usr/share/dpx.lua")==H.file("src/graphics/dpx.lua"))
assert(after.preferences({u=after.users.users.sam,cwd="/home/sam"}).profile=="Custom")
H.report("PASS dev.2 DSH to dev.3 with on-disk old media, users, file, settings, desktop, hello and APT",H.used())
