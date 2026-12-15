local mode=... or "normal"
local _,romRequire=...
local D={mode=mode,version=(assert(loadfile("/dos/.system/version.lua"))())}
local function module(name)
    local f,why=loadfile("/dos/.system/src/"..name..".lua")
    assert(f,why)
    return f(D)
end
D.module=module
D.require=romRequire or require
local function boot()
    if mode=="recovery" then print("DOS maintenance: CraftOS. Run dos-install repair.") return end
    assert(({normal=true,verbose=true,quiet=true,single=true})[mode],"Unknown boot mode")
    for _,name in ipairs({"lib/io","filesystem/vfs","process/scheduler","security/users",
        "drivers/devices","network/http","network/peer","services/manager","lib/packages",
        "tui/ui","shell/dsh","commands/files","commands/text","commands/system",
        "commands/network","commands/packages","lib/multimedia","apps/native","apps/web","commands/update","commands/desktop","init/init"}) do
        module(name)
        if mode=="verbose" then print("[ OK ] "..name) end
    end
    D.hostname=D.read("/etc/hostname","dos"):match("[%w_-]+") or "dos"
    D.language=D.read("/etc/lang","en"):match("es") or "en"
    D.log("Boot "..D.version.." "..mode)
    assert(D.users.users.root and D.users.shadow.root,"Damaged accounts. Restore the last known backup.")
    D.packages.recover()
    D.init()
    D.process.run()
end
local ok,e=pcall(boot)
if D.flush then pcall(D.flush) end
if D.peer then pcall(D.peer.close) end
if D.fs then
    for path in pairs(D.fs.mounts) do pcall(D.fs.mount,D.admin,nil,path:sub(6)) end
end
term.setCursorBlink(false)
if not ok then
    printError(tostring(e))
    print("Recovery: CraftOS. Re-run installer with repair.")
elseif D.exit=="update" then
    local setup=assert(load(D.upgrade.files["src/boot/setup.lua"],"@setup","t",_ENV))
    local success,why=pcall(setup,D.upgrade.files,"update",D.upgrade.pin,D.upgrade.digest)
    if not success then printError(why) end
    print("Back in CraftOS. Run startup to return to DOS.")
elseif D.exit=="reboot" then os.reboot()
elseif D.exit=="shutdown" then os.shutdown()
elseif D.exit=="uninstall" then assert(loadfile("/dos-uninstall.lua"))() end
