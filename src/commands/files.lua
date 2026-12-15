local D=...
local c,V=D.cmd,D.fs
c("pwd","","Print working directory.",function(p) return p.cwd.."\n" end,0,0)
c("cd","[DIR]","Change the working directory.",function(p,a)
    local m=V.stat(p,a[1] or p.u.home)
    assert(m.dir,"Not a directory")
    p.cwd=V.access(p,m.path,1)
    p.env.PWD=p.cwd
end,0,1)
local function describe(m)
    return ("%s%s %d:%d %6d %s%s"):format(m.link and "l" or (m.dir and "d" or "-"),
        m.mode,m.uid,m.gid,m.size,m.path,m.link and (" -> "..m.link) or "")
end
c("ls","[-lah] [DIR]","List files. l shows mode and owner, a includes dot files, h scales sizes.",function(p,a)
    local flags=a[1] and a[1]:match("^%-([lah]+)$") or ""
    if flags~="" then table.remove(a,1) end
    assert(#a<=1,"One directory only")
    local dir,out=a[1] or ".",{}
    for _,name in ipairs(V.list(p,dir)) do
        if flags:find("a") or not name:match("^%.") then
            local m=V.stat(p,dir.."/"..name,true)
            local s=flags:find("l") and describe(m) or name..(m.dir and "/" or "")
            if flags:find("h") and flags:find("l") and m.size>=1024 then
                s=s:gsub(" "..m.size.." ",(" %.1fK "):format(m.size/1024),1)
            end
            out[#out+1]=s
        end
    end
    return table.concat(out,"\n").."\n"
end,0,2)
c("mkdir rmdir touch rm","PATH ...","Create directory, remove empty directory, ensure file exists or remove file.",function(p,a,_,cmd)
    for _,path in ipairs(a) do
        if cmd=="mkdir" then V.mkdir(p,path)
        elseif cmd=="touch" then V.write(p,path,"",true)
        else V.remove(p,path,cmd=="rmdir") end
    end
end,1)
c("cp mv","SRC DST","Copy or move one regular file to a new name.",function(p,a,_,cmd)
    assert(not V.exists(p,a[2]),"Destination exists")
    V.write(p,a[2],V.read(p,a[1]))
    if cmd=="mv" then V.remove(p,a[1]) end
end,2,2)
c("ln","-s TARGET LINK","Create logical symlink.",function(p,a)
    assert(a[1]=="-s","Only -s supported")
    V.link(p,a[2],a[3])
end,3,3)
c("file stat","PATH","Describe file type or metadata.",function(p,a,_,cmd)
    local m=V.stat(p,a[1],true)
    if cmd=="stat" then return describe(m).."\n" end
    if m.dir then return "directory\n" elseif m.link then return "symlink\n" end
    local s=V.read(p,a[1])
    return s:sub(1,4)=="\137PNG" and "PNG\n" or (s:find("%z") and "binary\n" or "text\n")
end,1,1)
c("chmod","MODE PATH","Set three octal permission digits.",function(p,a) V.set(p,a[2],a[1]) end,2,2)
c("chown","USER PATH","Change owner and primary group as root.",function(p,a)
    local u=assert(D.users.users[a[1]],"Unknown user")
    V.set(p,a[2],nil,u.uid,u.gid)
end,2,2)
c("tree find du","[DIR] [NAME]","Walk a tree without following links. find filters by substring. du counts bytes.",function(p,a,_,cmd)
    assert(cmd=="find" or #a<=1,"Unexpected filter")
    local out,total={},0
    local function walk(path,level)
        local m=V.stat(p,path,true)
        total=total+m.size
        if cmd=="tree" or (cmd=="find" and path:find(a[2] or "",1,true)) then
            out[#out+1]=("  "):rep(cmd=="tree" and level or 0)..path
        end
        if m.dir and not m.link then
            local ok,t=pcall(V.list,p,path)
            if not ok then out[#out+1]=path.." [denied]" return end
            for _,name in ipairs(t) do walk(V.norm(p.cwd,path.."/"..name),level+1) end
        end
    end
    walk(a[1] or ".",0)
    return (cmd=="du" and tostring(total) or table.concat(out,"\n")).."\n"
end,0,2)
c("df diskutil","","Show free bytes and total disk capacity reported by CraftOS.",function()
    return "free "..tostring(fs.getFreeSpace("/dos")).." / "..tostring(fs.getCapacity("/dos")).."\n"
end,0,0)
