-- Host operations are private to the runtime. One journal for cooperative writes.
local D = ...
local base = "/dos"
local marker = base .. "/.txn"
local back, tmp = base .. "/.old", base .. "/.new"
local function readFile(path)
    local h, err = fs.open(path, "rb")
    assert(h, err)
    local ok, s = pcall(h.readAll)
    h.close()
    assert(ok, s)
    return s or ""
end
local function put(path, s)
    local h, err = fs.open(path, "wb")
    assert(h, err)
    local ok, e = pcall(h.write, s)
    h.close()
    assert(ok, e)
end
local function recover()
    if fs.exists(marker) then
        local path = readFile(marker)
        assert(path:sub(1,5)=="/dos/" and fs.combine("/",path)==path:sub(2)
            and not path:find("[\r\n]"), "Invalid transaction path")
        if fs.exists(back) then
            if fs.exists(path) then fs.delete(back) else fs.move(back,path) end
        end
        fs.delete(marker)
    end
    if fs.exists(tmp) then fs.delete(tmp) end
end
recover()
function D.read(path, fallback)
    if not fs.exists(base..path) then return fallback end
    return readFile(base..path)
end
function D.write(path, data)
    local target = base..path
    local n = fs.getFreeSpace(base)
    assert(n=="unlimited" or n>=math.max(#data,500)+1000,"Insufficient space")
    local ok, why = pcall(function()
        recover()
        put(tmp,data)
        assert(readFile(tmp)==data,"Short write")
        put(marker,target)
        if fs.exists(target) then fs.move(target,back) end
        fs.move(tmp,target)
        recover()
    end)
    if not ok then pcall(recover) error(why,0) end
end
function D.load(path, default)
    local raw = D.read(path)
    if not raw then return default end
    local obj = textutils.unserialize(raw)
    assert(type(obj)=="table","Damaged configuration "..path)
    return obj
end
function D.save(path,obj)
    D.write(path,textutils.serialize(obj,{compact=true}))
end
function D.copy(t)
    local out={}
    for k,v in pairs(t) do out[k]=v end
    return out
end
function D.lines(s)
    local out={}
    if s=="" then return out end
    for line in (s:gsub("\n$","").."\n"):gmatch("(.-)\n") do out[#out+1]=line end
    return out
end
function D.sorted(t)
    local a={}
    for k in pairs(t) do a[#a+1]=k end
    table.sort(a)
    return a
end
D.root={uid=0,gid=0,name="root",home="/root"}
D.admin={u=D.root,cwd="/",env={}}
D.logQueue={}
function D.log(message)
    local q=D.logQueue
    q[#q+1]=("[%d] %s"):format(math.floor(os.clock()),message:gsub("%c"," "):sub(1,180))
    if #q>100 then table.remove(q,1) end
end
function D.flush()
    if #D.logQueue==0 then return end
    local s=D.read("/var/log/syslog","")..table.concat(D.logQueue,"\n").."\n"
    if pcall(D.write,"/var/log/syslog",s:sub(-12288)) then D.logQueue={} end
end
