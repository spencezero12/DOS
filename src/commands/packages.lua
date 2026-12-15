local D=...
local A=D.packages
local function listing(t,q)
    local out={}
    for _,name in ipairs(D.sorted(t)) do
        local r=t[name]
        if not q or (name.." "..r.Description):lower():find(q:lower(),1,true) then
            out[#out+1]=name.." "..r.Version..(r.removed and " [config]" or "").." "..r.Description
        end
    end
    return table.concat(out,"\n").."\n"
end
local function status(r)
    local info=D.copy(assert(r,"Package not found"))
    info.Files=nil
    return textutils.serialize(info).."\n"
end
local function locked(fn)
    assert(not A.busy,"Package manager busy")
    A.busy=D.process.current and D.process.current.pid or true
    local ok,out=pcall(fn)
    A.busy=false
    if not ok then error(out,0) end
    return out
end
D.cmd("apt","update|upgrade|list|clean|autoremove|search|show|install|reinstall|remove|purge [names]",
    "Refresh the selected index or manage packages. install --optional includes recommendations.",function(p,a)
    local op=table.remove(a,1)
    if op=="list" then return listing(A.index()) end
    if op=="show" then return status(A.index()[a[1]]) end
    if op=="search" then return listing(A.index(),assert(a[1],"Missing search")) end
    D.rootOnly(p)
    return locked(function()
        if op=="update" then return A.update().." packages indexed\n" end
        if op=="clean" then A.clean() return end
        local optional=op=="install" and a[1]=="--optional"
        if optional then table.remove(a,1) end
        if op=="upgrade" or op=="autoremove" then assert(#a==0,"No package argument")
        else assert(({install=true,reinstall=true,remove=true,purge=true})[op] and #a>0,"Use apt --help") end
        A.apply(op,a,nil,optional)
    end)
end,1)
D.cmd("dpkg","-l | -s|-L|-r NAME | -i FILE.dospkg","Manage local DOS packages. Dependencies must already be installed.",function(p,a)
    local op,name=a[1],a[2]
    if op=="-l" then return listing(A.list()) end
    assert(name,"Missing operand")
    if op=="-s" then return status(A.list()[name]) end
    if op=="-L" then return table.concat(assert(A.list()[name],"Not installed").Files,"\n").."\n" end
    D.rootOnly(p)
    return locked(function()
        if op=="-r" then A.apply("remove",{name})
        elseif op=="-i" then
            local pkg=assert(textutils.unserializeJSON(D.fs.read(p,name),{parse_empty_array=false}),"Corrupt package")
            A.apply("install",{pkg.Package},pkg)
        else error("Use dpkg --help") end
    end)
end,1,2)
