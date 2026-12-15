local D=...
local V=D.fs
local A={}
D.packages=A
local db,cache,journal="/var/lib/apt/status","/var/cache/apt/index","/var/lib/apt/rollback"
local function channel()
    local name=D.read("/etc/apt/channel","stable"):match("^%s*(%w+)%s*$")
    assert(({stable=true,testing=true,unstable=true})[name],"Unknown channel")
    return name
end
local function valid(name)
    return type(name)=="string" and name:match("^[a-z][a-z0-9%-]*$") and #name<=48
end
local function version(s)
    assert(type(s)=="string","Missing package version")
    local a,b,c=s:match("^(%d+)%.(%d+)%.(%d+)$")
    assert(a and #a<=4 and #b<=4 and #c<=4,"Expected x.y.z version")
    return tonumber(a)*100000000+tonumber(b)*10000+tonumber(c)
end
local catalog
function A.trusted()
    if not catalog then
        local source=assert(D.read("/.system/repository/stable/Packages.json"))
        local data=assert(textutils.unserializeJSON(source,{parse_empty_array=false}))
        catalog={}
        for _,v in ipairs(data.Packages) do catalog[v.Package]=v end
    end
    return catalog
end
local function official(pkg)
    local v=A.trusted()[pkg.Package]
    assert(v and v.Source and v.Source==pkg.Source and v.SHA256==pkg.SHA256 and v.CodeHash==pkg.CodeHash
        and v.Version==pkg.Version and v["Installed-Size"]==pkg["Installed-Size"],"Untrusted native module")
    return v
end
local function expand(pkg)
    if not pkg.Source or next(pkg.Files) then return pkg end
    local trusted=official(pkg)
    local data=D.read("/.system/"..trusted.Source)
    if not data then
        local pin=D.read("/.system/revision","")
        assert(#pin==40 and pin:match("^%x+$"),"No package source. Use the offline installer.")
        data=D.net.request("https://raw.githubusercontent.com/spencezero12/DOS/"..pin.."/"..trusted.Source,32768)
    end
    assert(D.hash(data)==trusted.CodeHash,"Module integrity error")
    local out=D.copy(pkg)
    out.Files={["/usr/share/"..pkg.Package..".lua"]=data}
    return A.check(out)
end
function A.check(pkg)
    assert(type(pkg)=="table" and valid(pkg.Package) and pkg.Package~="dos-base","Invalid package")
    version(pkg.Version)
    assert(pkg.Architecture=="cc" and type(pkg.Description)=="string" and type(pkg.License)=="string"
        and type(pkg.Maintainer)=="string" and type(pkg.Files)=="table","Invalid metadata")
    for _,k in ipairs({"Depends","Conflicts","Recommends"}) do
        assert(type(pkg[k])=="table","Missing "..k)
        for i,v in pairs(pkg[k]) do
            assert(type(i)=="number" and i>=1 and i<=#pkg[k] and valid(v),"Invalid "..k)
        end
    end
    if pkg.Source then
        official(pkg)
        if not next(pkg.Files) then return pkg end
    end
    local input,n,files={},0,0
    for _,path in ipairs(D.sorted(pkg.Files)) do
        V.packagePath(path)
        local data=pkg.Files[path]
        assert(type(data)=="string" and #data<=32768,"Invalid payload")
        input[#input+1]=path.."\0"..#data.."\0"..data
        n,files=n+#data,files+1
    end
    assert((files>=1 or (pkg.Meta and #pkg.Depends>0)) and files<=64 and n<=65536 and n==pkg["Installed-Size"],"Wrong package size")
    assert(D.hash(table.concat(input))==pkg.SHA256,"Package checksum mismatch")
    return pkg
end
local function index()
    local name=channel()
    local raw=D.load(cache)
    if raw and raw.channel==name then return raw.packages end
    return {}
end
function A.update()
    local name,out=channel(),{}
    local sources={D.read("/etc/apt/sources.list","")}
    for _,file in ipairs(fs.list("/dos/etc/apt/sources.list.d")) do
        if file:match("%.list$") then sources[#sources+1]=D.read("/etc/apt/sources.list.d/"..file) end
    end
    for _,s in ipairs(sources) do
        for _,line in ipairs(D.lines(s)) do
            if not line:match("^%s*#") and line:find("%S") then
                local ch,url=line:match("^%s*(%w+)%s+(%S+)%s*$")
                assert(ch==name,"Source channel mismatch")
                local body
                if url=="builtin" then body=D.read("/.system/repository/"..name.."/Packages.json")
                elseif url:match("^https://") then body=D.net.request(url,131072)
                else
                    assert(url:sub(1,1)=="/","Use HTTPS or absolute path")
                    body=V.read(D.admin,url)
                end
                local data=assert(textutils.unserializeJSON(body,{parse_empty_array=false}),"Invalid package index")
                assert(data.Channel==name and type(data.Packages)=="table","Incorrect channel")
                for _,pkg in ipairs(data.Packages) do
                    A.check(pkg)
                    local prev=out[pkg.Package]
                    if prev then assert(prev.Version~=pkg.Version,"Duplicate package version") end
                    if not prev or version(pkg.Version)>version(prev.Version) then out[pkg.Package]=pkg end
                end
            end
        end
    end
    D.save(cache,{channel=name,packages=out})
    return #D.sorted(out)
end
function A.list() return D.load(db,{}) end
local function undo(path,entry)
    if entry.exists then
        if D.read(path)~=entry.data then D.write(path,entry.data) end
    elseif fs.exists("/dos"..path) then fs.delete("/dos"..path) end
end
function A.recover()
    local snapshot=D.load(journal)
    if snapshot then
        for path,entry in pairs(snapshot) do
            if path~=db then V.packagePath(path) end
            undo(path,entry)
        end
        fs.delete("/dos"..journal)
        D.log("Rolled back package transaction")
    end
end
local function transact(changes,records)
    assert(not D.read(journal),"Unresolved package transaction")
    changes[db]=textutils.serialize(records,{compact=true})
    local previous,needed={},2048
    for path,data in pairs(changes) do
        local old=D.read(path)
        previous[path]={exists=old~=nil,data=old}
        needed=needed+math.max(500,data and #data or 0)
    end
    local raw=textutils.serialize(previous,{compact=true})
    local free=fs.getFreeSpace("/dos")
    assert(free=="unlimited" or free>=needed+2*#raw+2048,"Insufficient rollback space")
    D.write(journal,raw)
    local ok,why=pcall(function()
        for _,path in ipairs(D.sorted(changes)) do
            local data=changes[path]
            if data then D.write(path,data)
            elseif fs.exists("/dos"..path) then fs.delete("/dos"..path) end
        end
        fs.delete("/dos"..journal)
    end)
    if not ok then A.recover() error(why,0) end
end
local function verifyPlan(records)
    local owners={}
    for name,r in pairs(records) do
        for _,path in ipairs(r.Files) do
            assert(not owners[path],"File conflict "..path)
            owners[path]=name
        end
        if not r.removed then
            for _,dep in ipairs(r.Depends) do assert(records[dep] and not records[dep].removed,"Required by "..name) end
            for _,dep in ipairs(r.Conflicts) do assert(not records[dep] or records[dep].removed,"Conflict with "..dep) end
        end
    end
    return owners
end
function A.apply(op,names,localPkg,optional)
    local records,available=A.list(),localPkg and {} or index()
    if localPkg then available[localPkg.Package]=A.check(localPkg) end
    local old=verifyPlan(records)
    local changes,visiting,done={},{},{}
    local function add(name,manual)
        assert(valid(name) and name~="dos-base","Invalid or essential package")
        assert(not visiting[name],"Dependency cycle: "..name)
        local prev=records[name]
        if done[name] or (prev and not prev.removed and not manual and op~="upgrade") then
            if manual then prev.auto=false end
            return
        end
        local pkg=available[name]
        if op=="upgrade" and prev and (not pkg or version(prev.Version)>=version(pkg.Version)) then return end
        assert(pkg,"Unavailable: "..name..". Try apt update")
        A.check(pkg)
        if prev then assert(version(pkg.Version)>=version(prev.Version),"Downgrade refused") end
        visiting[name]=true
        for _,dep in ipairs(pkg.Depends) do add(dep,false) end
        if optional then
            for _,dep in ipairs(pkg.Recommends) do if available[dep] then add(dep,false) end end
        end
        visiting[name],done[name]=nil,true
        pkg=expand(pkg)
        if prev then
            for _,path in ipairs(prev.Files) do
                if not prev.Bundled and not pkg.Files[path] and not path:match("^/etc/") then changes[V.packagePath(path)]=false end
            end
        end
        local entry=D.copy(pkg)
        entry.Files=D.sorted(pkg.Files)
        -- Offline installs keep the verified module once. Publish its VFS path
        -- atomically with the status record. Ignore any flag from an index.
        entry.Bundled=nil
        if pkg.Source and D.read("/.system/"..official(pkg).Source)==pkg.Files["/usr/share/"..name..".lua"] then
            entry.Bundled=true
        end
        entry.auto=not manual and (not prev or prev.auto==true)
        for _,path in ipairs(entry.Files) do
            assert(not old[path] or old[path]==name,"File owned by another package")
            local exists=fs.exists("/dos"..path)
            assert(not exists or old[path]==name,"Unmanaged file "..path)
            if entry.Bundled then
                V.packagePath(path)
                assert(not exists,"Physical file conflicts with bundled package "..name)
            elseif not exists or not path:match("^/etc/") then changes[path]=pkg.Files[path] end
        end
        if prev then
            for _,path in ipairs(prev.Files) do
                if path:match("^/etc/") and not pkg.Files[path] then entry.Files[#entry.Files+1]=path end
            end
        end
        records[name]=entry
    end
    local function remove(name,purge)
        assert(name~="dos-base","Essential package")
        local r=assert(records[name],"Not installed: "..name)
        local keep={}
        for _,path in ipairs(r.Files) do
            V.packagePath(path)
            if path:match("^/etc/") and not purge then keep[#keep+1]=path elseif not r.Bundled then changes[path]=false end
        end
        if #keep>0 then r.Files,r.removed=keep,true else records[name]=nil end
    end
    if op=="upgrade" then
        for _,name in ipairs(D.sorted(records)) do if not records[name].removed and not records[name].Essential then add(name,false) end end
    elseif op=="autoremove" then
        local used={}
        local function mark(name)
            if used[name] or not records[name] then return end
            used[name]=true
            for _,dep in ipairs(records[name].Depends) do mark(dep) end
            for _,dep in ipairs(records[name].Recommends) do mark(dep) end
        end
        for name,r in pairs(records) do if not r.auto and not r.removed then mark(name) end end
        for _,name in ipairs(D.sorted(records)) do
            if records[name].auto and not used[name] then remove(name,false) end
        end
    else
        for _,name in ipairs(names) do
            if op=="remove" or op=="purge" then remove(name,op=="purge")
            else
                if op=="reinstall" then assert(records[name] and not records[name].removed,"Not installed") end
                add(name,true)
            end
        end
    end
    verifyPlan(records)
    -- Setup already migrates bundled modules. An empty upgrade needs no journal.
    if op=="upgrade" and not next(done) then return end
    transact(changes,records)
    D.installed=records
    local report=op.." "..table.concat(names," ")
    D.log("apt "..report)
    pcall(D.write,"/var/log/apt/history",(D.read("/var/log/apt/history","")..report.."\n"):sub(-4096))
end
A.index=index
function A.clean()
    if fs.exists("/dos"..cache) then fs.delete("/dos"..cache) end
end


-- Native privileges are available only to modules pinned inside the verified base.
local loaded={}
function D.has(name)
    D.installed=D.installed or A.list()
    local pkg=D.installed[name]
    return pkg~=nil and not pkg.removed
end
function D.cachedSource(path)
    local name=path:match("^/usr/share/([a-z][a-z0-9%-]*)%.lua$")
    if not name or not D.has(name) or not D.installed[name].Bundled then return end
    local ref=A.trusted()[name]
    if ref and ref.Source and ref.Source==D.installed[name].Source then return "/.system/"..ref.Source end
end
function D.ext(name)
    assert(D.has(name),"Run sudo apt update and sudo apt install "..name)
    local ref=assert(A.trusted()[name],"Unknown native package")
    assert(ref.Source,"Cannot load a metapackage")
    if loaded[name] then return loaded[name] end
    local path="/usr/share/"..name..".lua"
    local code=assert(D.read(D.cachedSource(path) or path),"Missing module. Reinstall "..name)
    assert(D.hash(code)==ref.CodeHash,"Changed module. Reinstall "..name)
    local factory=assert(load(code,"@"..ref.Source,"t",_ENV))
    local result=assert(factory(D),"Missing module interface")
    loaded[name]=result
    return result
end
