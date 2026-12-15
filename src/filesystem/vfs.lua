local D=...
local V, meta, mounts={},D.load("/.metadata",{}),{}
D.fs=V
local pathDB="/.metadata"
local function parent(path) return path:match("^(.*)/[^/]+$")~="" and path:match("^(.*)/[^/]+$") or "/" end
V.parent=parent
function V.norm(cwd,path)
    assert(type(path)=="string" and path~="" and #path<=512,"Invalid path")
    if path:sub(1,1)~="/" then path=cwd.."/"..path end
    local a={}
    for part in path:gmatch("[^/]+") do
        if part==".." then table.remove(a)
        elseif part~="." then
            assert(#part<=128 and not part:find('[%c\\:*?"<>|]') and not part:match("[%. ]$"),"Invalid filename")
            a[#a+1]=part
        end
    end
    assert(not (a[1] or ""):match("^%."),"Reserved root path")
    return "/"..table.concat(a,"/")
end
local function host(path)
    local bundled=D.cachedSource and D.cachedSource(path)
    if bundled then return "/dos"..bundled,true end
    for mount,device in pairs(mounts) do
        if path==mount or path:sub(1,#mount+1)==mount.."/" then
            return device..path:sub(#mount+1),true
        end
    end
    return "/dos"..path,false
end
local function stat(path)
    local m=meta[path]
    if m then return m end
    local dir=fs.isDir(host(path))
    local mode=dir and "755" or "644"
    if path=="/tmp" or path=="/var/tmp" then mode="777"
    elseif path=="/root" or path=="/var/lib" then mode="700"
    elseif path=="/etc/shadow" or path=="/etc/sudoers" then mode="600"
    elseif path:match("^/bin/") or path:match("^/usr/bin/") then mode="755" end
    return {uid=0,gid=0,mode=mode}
end
local function check(p,path,bit)
    if p.u.uid==0 then return end
    local m=stat(path)
    local i=p.u.uid==m.uid and 1 or (p.u.gid==m.gid and 2 or 3)
    assert(bit32.band(tonumber(m.mode:sub(i,i)),bit)==bit,path..": permission denied")
end
local function resolve(p,path,noFollow,depth)
    assert((depth or 0)<12,"Symlink loop")
    path=V.norm(p.cwd,path)
    local cur=""
    for part in path:gmatch("[^/]+") do
        if cur~="" then check(p,cur,1) end
        cur=cur.."/"..part
        local m=meta[cur]
        if m and m.link and (not noFollow or cur~=path) then
            return resolve(p,m.link..path:sub(#cur+1),noFollow,(depth or 0)+1)
        end
    end
    return path
end
V.resolve=resolve
local function builtin(path)
    local name=path:match("^/bin/([^/]+)$")
    return name and D.commands and D.commands[name]
end
function V.stat(p,path,nolink)
    path=resolve(p,path,nolink)
    if builtin(path) then return {uid=0,gid=0,mode="755",path=path,size=0,dir=false} end
    local h=host(path)
    assert(fs.exists(h),path..": not found")
    local m=D.copy(stat(path))
    m.dir,m.size,m.path=fs.isDir(h),fs.getSize(h),path
    return m
end
function V.exists(p,path)
    path=resolve(p,path)
    return builtin(path)~=nil or fs.exists(host(path))
end
function V.access(p,path,bit)
    path=resolve(p,path)
    check(p,path,bit)
    return path
end
function V.list(p,path)
    path=V.access(p,path,4)
    check(p,path,1)
    local a={}
    if path=="/bin" and D.commands then a=D.sorted(D.commands) end
    if path=="/usr/share" and D.cachedSource then
        for name,pkg in pairs(D.packages.trusted()) do
            local leaf=name..".lua"
            if pkg.Source and D.cachedSource(path.."/"..leaf) and not fs.exists("/dos"..path.."/"..leaf) then
                a[#a+1]=leaf
            end
        end
    end
    for _,name in ipairs(fs.list(host(path))) do
        if path~="/" or name:sub(1,1)~="." then a[#a+1]=name end
    end
    table.sort(a)
    return a
end
local virtual={
    ["/dev/null"]=function() return "" end,
    ["/proc/uptime"]=function() return tostring(os.clock()).."\n" end,
    ["/proc/version"]=function() return "DOS "..D.version.."\n" end,
    ["/sys/hostname"]=function() return D.hostname.."\n" end
}
function V.read(p,path)
    path=V.access(p,path,4)
    if virtual[path] then return virtual[path]() end
    if builtin(path) then return builtin(path).usage.."\n" end
    local hpath=host(path)
    assert(fs.exists(hpath) and not fs.isDir(hpath),path..": not a regular file")
    assert(fs.getSize(hpath)<=524288,"File exceeds 512 KiB limit")
    local h,err=fs.open(hpath,"rb")
    assert(h,err)
    local ok,s=pcall(h.readAll)
    h.close()
    assert(ok,s)
    return s or ""
end
local protected={["/"]=true,["/etc/passwd"]=true,["/etc/shadow"]=true,["/etc/group"]=true,
    ["/etc/sudoers"]=true,["/sbin/init"]=true,["/etc/services"]=true}
local function writable(p,path,remove)
    assert(not protected[path] and not virtual[path] and not path:match("^/bin/"),"Essential path")
    local h,mount=host(path)
    assert(not mount,"Read-only mount or bundled module")
    local dir=parent(path)
    assert(fs.isDir(host(dir)),"Missing parent directory")
    if remove or not fs.exists(h) then
        check(p,dir,3)
        local uid=stat(path).uid
        if remove and (dir=="/tmp" or dir=="/var/tmp") then
            assert(p.u.uid==0 or uid==p.u.uid,"Not the owner")
        end
    else check(p,path,2) end
    return h
end
local function update(path,m)
    local old=meta[path]
    meta[path]=m
    local ok,e=pcall(D.save,pathDB,meta)
    if not ok then meta[path]=old error(e,0) end
end
local function create(p,path,mode,action,link)
    local m={uid=p.u.uid,gid=p.u.gid,mode=mode,link=link}
    update(path,m)
    local ok,e=pcall(action)
    if not ok then update(path,nil) error(e,0) end
end
function V.write(p,path,s,append)
    path=resolve(p,path)
    if path=="/dev/null" then return end
    local h=writable(p,path)
    if fs.exists(h) and append then s=V.read(p,path)..s end
    assert(#s<=524288,"File exceeds 512 KiB limit")
    assert(not fs.isDir(h),"Is a directory")
    if not fs.exists(h) then create(p,path,"600",function() D.write(path,s) end)
    else D.write(path,s) end
end
function V.mkdir(p,path)
    path=resolve(p,path,true)
    local h=writable(p,path)
    assert(not fs.exists(h),"Path exists")
    create(p,path,"700",function() fs.makeDir(h) end)
end
function V.link(p,target,path)
    path=resolve(p,path,true)
    assert(not fs.exists(writable(p,path)),"Path exists")
    create(p,path,"777",function() D.write(path,"") end,V.norm(p.cwd,target))
end
function V.remove(p,path,dir)
    path=resolve(p,path,true)
    assert(not mounts[path] and not path:match("^/[^/]+$"),"Reserved path")
    local h=writable(p,path,true)
    assert(fs.exists(h),"Missing path")
    if dir then assert(fs.isDir(h) and #fs.list(h)==0,"Expected empty directory")
    else assert(not fs.isDir(h),"Is a directory") end
    fs.delete(h)
    if meta[path] then update(path,nil) end
end
function V.set(p,path,mode,uid,gid)
    path=V.stat(p,path).path
    assert(not (D.cachedSource and D.cachedSource(path)),"Read-only bundled module")
    local m=D.copy(stat(path))
    assert(p.u.uid==0 or (m.uid==p.u.uid and not uid and not gid),"Permission denied")
    assert(not protected[path] and not virtual[path] and not builtin(path),"Essential path")
    if mode then assert(mode:match("^[0-7][0-7][0-7]$"),"Expected octal mode") m.mode=mode end
    m.uid,m.gid=uid or m.uid,gid or m.gid
    update(path,m)
end
function V.mount(p,side,name)
    assert(p.u.uid==0 and name:match("^[%w_-]+$"),"Invalid mount or permission")
    local path="/mnt/"..name
    if side then
        assert(peripheral.getType(side)=="drive","Expected drive")
        local point=assert(disk.getMountPath(side),"No data disk")
        assert(not mounts[path] and not fs.exists("/dos"..path),"Path exists")
        fs.makeDir("/dos"..path)
        mounts[path]="/"..point
    else
        assert(mounts[path],"Unknown mount")
        mounts[path]=nil
        if #fs.list("/dos"..path)==0 then fs.delete("/dos"..path) end
    end
end
V.mounts=mounts
function V.temp(p)
    for i=1,64 do
        local name=("/tmp/dos-%d-%d-%d"):format(p.pid,os.epoch("utc"),i)
        if not V.exists(p,name) then
            V.write(p,name,"")
            p.temporary=p.temporary or {}
            p.temporary[#p.temporary+1]=name
            return name
        end
    end
    error("No free temporary filename")
end
function V.cleanup(p)
    for _,path in ipairs(p.temporary or {}) do
        if meta[path] and meta[path].uid==p.u.uid then pcall(V.remove,p,path,false) end
    end
    p.temporary=nil
end
function V.packagePath(path)
    assert(path==V.norm("/",path) and path==resolve(D.admin,path),"Unsafe package path")
    assert(path:match("^/usr/bin/[%w._-]+$") or path:match("^/usr/share/[%w._-]+$")
        or path:match("^/etc/opt/[%w._-]+$"),"Disallowed package path")
    assert(not meta[path],"User-managed path")
    return path
end

-- Private streaming reader for trusted codecs. Never expose a physical path.
function V.stream(p,path)
    path=V.access(p,path,4)
    local real=host(path)
    assert(fs.exists(real) and not fs.isDir(real),"Expected a local file")
    local h=assert(fs.open(real,"rb"))
    return h,fs.getSize(real)
end
