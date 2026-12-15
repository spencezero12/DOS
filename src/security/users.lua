local D=...
local crypto=assert(loadfile("/dos/.system/src/security/sha256.lua"))(D.pause)
D.hash=crypto.hash
local U={users=D.load("/etc/passwd",{}),groups=D.load("/etc/group",{root=0,users=100}),
    sudo=D.load("/etc/sudoers",{}),shadow=D.load("/etc/shadow",{})}
D.users=U
local function validate(name)
    assert(type(name)=="string" and name:match("^[a-z][a-z0-9_-]*$") and #name<=24,"Invalid name")
end
function U.password(name,pass)
    assert(#pass>=8 and #pass<=128,"Use 8-128 characters")
    local salt=D.hash(name..":"..os.getComputerID()..":"..os.epoch("utc")..":"..math.random()):sub(1,32)
    return {salt=salt,rounds=256,digest=crypto.derive(pass,salt,256)}
end
function U.verify(name,password)
    local rec=U.shadow[name]
    if not rec or not U.users[name] or #password>128 then return false end
    local digest=crypto.derive(password,rec.salt,rec.rounds)
    local diff=0
    for i=1,64 do diff=bit32.bor(diff,bit32.bxor(digest:byte(i),rec.digest:byte(i) or 0)) end
    return diff==0
end
local function save()
    D.save("/etc/group",U.groups)
    D.save("/etc/sudoers",U.sudo)
    D.save("/etc/shadow",U.shadow)
    D.save("/etc/passwd",U.users)
end
function U.add(name,pass,admin)
    validate(name)
    assert(not U.users[name],"User exists")
    local id=0
    if name~="root" then
        id=math.max(1000,tonumber(D.read("/.uid","1000")))
        D.write("/.uid",tostring(id+1))
    end
    local rec=U.password(name,pass)
    local home=id==0 and "/root" or "/home/"..name
    if id>0 then
        D.fs.mkdir(D.admin,home)
        D.fs.set(D.admin,home,"700",id,100)
    end
    U.users[name]={uid=id,gid=id==0 and 0 or 100,home=home,name=name}
    U.shadow[name]=rec
    if admin then U.sudo[name]=true end
    save()
end
function U.change(name,pass)
    assert(U.users[name],"Unknown user")
    U.shadow[name]=U.password(name,pass)
    D.save("/etc/shadow",U.shadow)
end
function U.manage(cmd,name,value)
    validate(name)
    if cmd=="groupadd" then
        assert(not U.groups[name],"Group exists")
        local n=100
        for _,v in pairs(U.groups) do n=math.max(n,v) end
        U.groups[name]=n+1
    elseif cmd=="groupdel" then
        local id=assert(U.groups[name],"No group")
        assert(id>100,"Essential group")
        for _,u in pairs(U.users) do assert(u.gid~=id,"Group in use") end
        U.groups[name]=nil
    else
        assert(name~="root" and U.users[name],"Invalid user")
        if cmd=="userdel" then
            for _,p in pairs(D.process.tasks) do assert(p.u.name~=name,"Active user") end
            U.users[name],U.shadow[name],U.sudo[name]=nil,nil,nil
        elseif value=="+sudo" or value=="-sudo" then U.sudo[name]=value=="+sudo" or nil
        else U.users[name].gid=assert(U.groups[value],"Unknown group") end
    end
    save()
end
function U.secret(prompt)
    write(prompt or "Password: ")
    return read("*")
end
function U.newpass()
    local a=U.secret("New password: ")
    assert(a==U.secret("Repeat: "),"Passwords differ")
    return a
end
function U.session(p,u)
    p.u,p.cwd,p.alias,p.functions,p.jobs,p.history=u,u.home,{},{},{},{}
    p.env={PATH="/bin:/usr/bin",HOME=u.home,USER=u.name,SHELL="/bin/dsh",PWD=u.home,
        HOSTNAME=D.hostname,TERM=term.isColor() and "cc-color" or "cc",LANG=D.language}
    for k,v in D.read("/etc/profile",""):gmatch("([%w_]+)=([^\n]+)") do p.env[k]=v end
    local h=u.home.."/.history"
    if D.fs.exists(p,h) then p.history=D.lines(D.fs.read(p,h)) end
end
