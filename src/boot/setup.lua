-- Receives verified sources from the online bootstrap or the offline bundle.
local files,mode,revision,digest=...
local stage,old,marker="/dos-stage","/dos-previous","/dos-install.state"
local launcher="/startup.lua"
local remove="/dos-uninstall.lua"
local function get(path)
    if not fs.exists(path) then return nil end
    local h=assert(fs.open(path,"rb"))
    local s=h.readAll() or ""
    h.close()
    return s
end
local function put(path,data)
    local dir=fs.getDir(path)
    if not fs.exists(dir) then fs.makeDir(dir) end
    local h=assert(fs.open(path,"wb"))
    local ok,e=pcall(h.write,data)
    h.close()
    assert(ok,e)
    assert(get(path)==data,"Write verification failed: "..path)
end
local function save(path,t) put(path,textutils.serialize(t,{compact=true})) end
local function rollback()
    local record=textutils.unserialize(get(marker) or "")
    assert(type(record)=="table" and record.kind=="DOS installation v1","Foreign or damaged install journal")
    if fs.exists(old) then
        assert(get(old.."/.owner")=="DOS1","Foreign rollback directory")
        if fs.exists("/dos") then
            assert(get("/dos/.owner")=="DOS1" and not fs.exists(stage),"Ambiguous rollback")
            fs.move("/dos",stage)
        end
        fs.move(old,"/dos")
    elseif not record.repair and fs.exists("/dos") then
        assert(get("/dos/.owner")=="DOS1" and not fs.exists(stage),"Ambiguous setup")
        fs.move("/dos",stage)
    end
    if fs.exists(stage) then
        assert(get(stage.."/.owner")=="DOS1","Foreign staging directory")
        for _,entry in ipairs({{launcher,"start"},{remove,"remove"}}) do
            local path,key=entry[1],entry[2]
            local before=get(stage.."/.rollback-"..key)
            local current=get(path)
            if current~=before then
                local expected=get(stage.."/.system/"..(key=="start" and "startup.lua" or "uninstall.lua"))
                assert(expected and (not current or expected:sub(1,#current)==current),"Host file changed. Restore manually.")
                if before then put(path,before) elseif current then fs.delete(path) end
            end
        end
        fs.delete(stage)
    end
    fs.delete(marker)
    print("Recovered previous installation state.")
end
if fs.exists(marker) then rollback() end
assert(not fs.exists(old) and not fs.exists(stage),"Preserve and move existing /dos-stage or /dos-previous before retrying")
local repair=fs.exists("/dos")
if repair then
    assert(get("/dos/.owner")=="DOS1","Foreign /dos directory")
    assert(mode=="repair" or mode=="update","DOS detected. Run installer with repair or update")
    for _,pair in ipairs({{launcher,"startup.lua"},{remove,"uninstall.lua"}}) do
        local existing=get(pair[1])
        assert(not existing or existing==get("/dos/.system/"..pair[2]),"Modified host file: "..pair[1])
    end
else
    assert(not fs.exists(remove),"Existing /dos-uninstall.lua")
    assert(not fs.exists("/startup") or fs.isDir("/startup"),"Existing /startup program takes precedence. Preserve it before installing.")
    assert(not fs.isDir(launcher),"Invalid startup path")
end
local version=files.VERSION:match("^%S+")
print("DOS "..version.." / "..os.version().." / ID "..os.getComputerID())
local dirs="bin boot dev etc/init.d etc/rc.d etc/apt/sources.list.d etc/opt home lib mnt opt proc root run sbin sys tmp usr/bin usr/lib usr/sbin usr/share var/cache/apt var/lib/apt var/log/apt var/tmp"
local system,defaults={},{}
for name,data in pairs(files) do
    if name:sub(1,7)=="rootfs/" then defaults["/"..name:sub(8)]=data
    else system["/.system/"..name]=data end
end
system["/.system/version.lua"]=("return %q\n"):format(version)
for _,path in ipairs({"/dev/null","/proc/uptime","/proc/version","/sys/hostname"}) do defaults[path]="" end
defaults["/sbin/init"]="/.system/src/init/init.lua\n"
if digest then system["/.system/digest"]=digest end
if revision then
    assert(#revision==40 and revision:match("^%x+$"),"Invalid revision")
    system["/.system/revision"]=revision
end
local count,estimate=0,36000
local function measure(path)
    if not fs.isDir(path) then return math.max(500,fs.getSize(path)) end
    local size=500
    for _,name in ipairs(fs.list(path)) do size=size+measure(fs.combine(path,name)) end
    return size
end
for _,data in pairs(system) do estimate=estimate+math.max(#data,500) count=count+1 end
if repair then
    for _,name in ipairs(fs.list("/dos")) do
        if name~=".system" then estimate=estimate+measure("/dos/"..name) end
    end
end
if fs.exists(launcher) then estimate=estimate+2*fs.getSize(launcher) end
local free=fs.getFreeSpace("/")
assert(free=="unlimited" or free>=estimate,"Insufficient space. Need "..estimate.." free bytes")
local host,lang,user,rpass,upass
local function prompt(s) write(s.." ") return read() end
local function chunk(name)
    return assert(load(assert(files[name],"Missing "..name),"@"..name,"t",_ENV))
end
local crypto=chunk("src/security/sha256.lua")(function() sleep(0) end)
if not repair then
    host=prompt("Hostname [dos]")
    if host=="" then host="dos" end
    assert(host:match("^[%w_-]+$") and #host<=32,"Invalid hostname")
    lang=prompt("Language en/es [en]")=="es" and "es" or "en"
    user=prompt("Admin user (lowercase)")
    assert(user:match("^[a-z][a-z0-9_-]*$") and user~="root" and #user<=24,"Invalid user")
    local D={load=function(_,v) return v end,pause=function() sleep(0) end}
    local env=setmetatable({loadfile=function(path)
        assert(path=="/dos/.system/src/security/sha256.lua")
        return function() return crypto end
    end},{__index=_ENV})
    assert(load(files["src/security/users.lua"],"@users","t",env))(D)
    print("Set root password. Use 8-128 characters.")
    rpass=D.users.password("root",D.users.newpass())
    print("Set "..user.." password.")
    upass=D.users.password(user,D.users.newpass())
    defaults["/etc/hostname"],defaults["/etc/lang"]=host,lang
end
if prompt(repair and "Back up and replace DOS system files? [y/N]" or "Install DOS and enable startup? [y/N]"):lower()~="y" then
    print("Cancelled")
    return
end
local function prepare()
    fs.makeDir(stage)
    put(stage.."/.owner","DOS1")
    if repair then
        for _,name in ipairs(fs.list("/dos")) do
            if name~=".owner" and name~=".system" and name~=".rollback-start" and name~=".rollback-remove" then
                fs.copy("/dos/"..name,stage.."/"..name)
            end
        end
    end
    for _,pair in ipairs({{launcher,"start"},{remove,"remove"}}) do
        local raw=get(pair[1])
        if raw then put(stage.."/.rollback-"..pair[2],raw) end
    end
    if not repair and get(launcher) then put(stage.."/.startup-original",get(launcher)) end
    for dir in dirs:gmatch("%S+") do fs.makeDir(stage.."/"..dir) end
    local ledger={}
    for path,data in pairs(system) do
        put(stage..path,data)
        ledger[path]=crypto.hash(data)
    end
    save(stage.."/.owned",ledger)
    for path,data in pairs(defaults) do
        if not fs.exists(stage..path) then put(stage..path,data) end
    end
    if not repair then
        fs.makeDir(stage.."/home/"..user)
        put(stage.."/.uid","1001")
        save(stage.."/.metadata",{["/home/"..user]={uid=1000,gid=100,mode="700"}})
        save(stage.."/etc/passwd",{root={uid=0,gid=0,name="root",home="/root"},
            [user]={uid=1000,gid=100,name=user,home="/home/"..user}})
        save(stage.."/etc/shadow",{root=rpass,[user]=upass})
        save(stage.."/etc/group",{root=0,users=100})
        save(stage.."/etc/sudoers",{[user]=true})
    else
        for _,path in ipairs({"/etc/passwd","/etc/shadow","/etc/group","/etc/sudoers","/.metadata"}) do
            assert(type(textutils.unserialize(get(stage..path) or ""))=="table","Restore "..path.." from a trusted backup first")
        end
        if mode=="repair" then
            for _,path in ipairs({"/etc/rc.d/enabled","/var/cache/apt/index"}) do
                local src=stage..path
                if fs.exists(src) and type(textutils.unserialize(get(src)))~="table" then fs.delete(src) end
            end
            for path,data in pairs(defaults) do
                if path:match("^/etc/apt/") or path=="/etc/profile" then put(stage..path,data) end
            end
        end
    end
    local db=stage.."/var/lib/apt/status"
    local installed=textutils.unserialize(get(db) or "{}")
    assert(type(installed)=="table","Restore package database from backup")
    if repair then
        local registry=assert(textutils.unserializeJSON(files["repository/stable/Packages.json"],{parse_empty_array=false}))
        for _,entry in ipairs(registry.Packages) do
            local rec=installed[entry.Package]
            if entry.Meta and rec and rec.Meta and not rec.removed then
                entry.auto=rec.auto
                installed[entry.Package]=entry
            end
            if entry.Source and rec and rec.Source and not rec.removed then
                local target="/usr/share/"..entry.Package..".lua"
                assert(rec.Files[1]==target,"Unrecognized installed path")
                local existing=get(stage..target)
                assert(not (rec.Bundled and existing),"Unmanaged file conflicts with "..target)
                local data=files[entry.Source] or existing
                if not data and rec.Bundled then data=get("/dos/.system/"..entry.Source) end
                if not data or crypto.hash(data)~=entry.CodeHash then
                    assert(revision and http,"Supply offline media for "..entry.Package)
                    local h,_,bad=http.get({url="https://raw.githubusercontent.com/spencezero12/DOS/"..revision.."/"..entry.Source,
                        binary=true,redirect=false,timeout=20})
                    if bad then bad.close() end
                    assert(h,"Module unavailable")
                    local ok,bytes=pcall(h.read,32769)
                    local status=h.getResponseCode()
                    h.close()
                    assert(ok and status==200,"Could not refresh "..entry.Package)
                    data=bytes
                end
                assert(data and crypto.hash(data)==entry.CodeHash,"Package update failed verification")
                if files[entry.Source] then
                    entry.Bundled=true
                    if existing then fs.delete(stage..target) end
                else put(stage..target,data) end
                entry.auto=rec.auto
                entry.Files={target}
                installed[entry.Package]=entry
            end
        end
        for _,rec in pairs(installed) do
            if rec.Source or rec.Meta then
                for _,name in ipairs(rec.Depends) do
                    assert(installed[name] and not installed[name].removed,"Install required package first: "..name)
                end
            end
        end
        if fs.exists(stage.."/var/cache/apt/index") then fs.delete(stage.."/var/cache/apt/index") end
    end
    installed["dos-base"]={Package="dos-base",Version=version,Description="DOS core",Depends={},Conflicts={},Recommends={},Files={},Essential=true}
    save(db,installed)
    for path,data in pairs(system) do assert(get(stage..path)==data,"Verification failed") end
    print("Verified "..count.." system files.")
end
local ok,why=pcall(prepare)
if not ok then
    if get(stage.."/.owner")=="DOS1" then fs.delete(stage) end
    error(why,0)
end
save(marker,{kind="DOS installation v1",repair=repair})
local done,e=pcall(function()
    if repair then fs.move("/dos",old) end
    fs.move(stage,"/dos")
    put(launcher,files["startup.lua"])
    put(remove,files["uninstall.lua"])
    fs.delete(marker)
end)
if not done then rollback() error(e,0) end
if repair then
    local backup="/dos-backup-"..os.epoch("utc")
    fs.move(old,backup)
    print("Backup "..backup)
end
print("DOS installed. Rebooting.")
os.reboot()
