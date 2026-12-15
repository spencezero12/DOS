-- In-memory CraftOS. Only test fixtures pass through this serializer.
local H={disk={[""]=true},input={},events={},printed={},time=0,free=1000000,serial=0,timers={},reboots=0}
local rawload=loadfile
function H.file(path)
    local f=assert(io.open(path,"rb"))
    local data=f:read("*a")
    f:close()
    return data
end
local function clean(path)
    local parts={}
    for x in path:gmatch("[^/]+") do
        if x==".." then if #parts>0 then table.remove(parts) end
        elseif x~="." then parts[#parts+1]=x end
    end
    return table.concat(parts,"/")
end
fs={}
function fs.combine(...) return clean(table.concat({...},"/")) end
function fs.exists(p) return H.disk[clean(p)]~=nil end
function fs.isDir(p) return H.disk[clean(p)]==true end
function fs.getDir(p) return clean(p):match("^(.*)/") or "" end
function fs.getSize(p) if fs.isDir(p) then return 0 end return #assert(H.disk[clean(p)],p) end
function fs.getCapacity() return 1000000 end
function H.used()
    local used=0
    for k,v in pairs(H.disk) do
        if k~="" then used=used+(v==true and 500 or math.max(500,#v)) end
    end
    return used
end
function fs.getFreeSpace() return H.free-H.used() end
function fs.makeDir(p)
    p=clean(p)
    if p=="" then return end
    assert(not fs.exists(p) or fs.isDir(p),p)
    fs.makeDir(fs.getDir(p))
    H.disk[p]=true
end
function fs.list(p)
    assert(fs.isDir(p),"Not directory: "..p)
    local out={}
    for k in pairs(H.disk) do
        if k~="" and fs.getDir(k)==clean(p) then out[#out+1]=k:match("[^/]+$") end
    end
    table.sort(out)
    return out
end
function fs.delete(p)
    p=clean(p)
    assert(p~="")
    if fs.isDir(p) then for _,child in ipairs(fs.list(p)) do fs.delete(p.."/"..child) end end
    H.disk[p]=nil
end
function fs.copy(src,dest)
    assert(not fs.exists(dest) and fs.exists(src),src.." -> "..dest)
    if fs.isDir(src) then
        fs.makeDir(dest)
        for _,name in ipairs(fs.list(src)) do fs.copy(src.."/"..name,dest.."/"..name) end
    else H.disk[clean(dest)]=H.disk[clean(src)] end
end
function fs.move(src,dest)
    if H.failMove==dest then H.failMove=nil error("Injected move failure "..dest) end
    fs.copy(src,dest)
    fs.delete(src)
end
function fs.open(path,mode)
    local p=clean(path)
    if fs.isDir(p) then return nil,"Is directory" end
    if mode=="wb" or mode=="w" then
        if H.failWrite==p then H.failWrite=nil return nil,"Injected write failure" end
        assert(fs.isDir(fs.getDir(p)),"Missing parent "..p)
        H.disk[p]=""
        return {write=function(s) assert(fs.getFreeSpace()>=#s-500,"Disk full") H.disk[p]=H.disk[p]..s end,close=function() end}
    end
    if not H.disk[p] then return nil,"Missing "..p end
    local data,at=H.disk[p],1
    return {readAll=function() return data:sub(at) end,read=function(n)
        if at>#data then return end
        local s=data:sub(at,at+n-1)
        at=at+#s
        return s
    end,close=function() end}
end
local function encode(v)
    if type(v)=="string" then return ("%q"):format(v) end
    if type(v)~="table" then return tostring(v) end
    local out={}
    for k,x in pairs(v) do out[#out+1]="["..encode(k).."]="..encode(x) end
    table.sort(out)
    return "{"..table.concat(out,",").."}"
end
local function unserialize(s)
    local f=load("return "..s,"fixture","t",{})
    if not f then return nil end
    local ok,v=pcall(f)
    if ok then return v end
end
local function json(s)
    -- JSON fixtures use strings, integer values, arrays and keyed objects.
    local words={}
    local text=s:gsub('%b""',function(q)
        words[#words+1]=q
        return "v"..#words.."x"
    end)
    text=text:gsub("%[","{"):gsub("%]","}"):gsub("(v%d+x)%s*:","[%1]="):gsub("v(%d+)x",function(i) return words[tonumber(i)] end)
    return unserialize(text)
end
textutils=romText or {serialize=encode,unserialize=unserialize,unserializeJSON=json,serializeJSON=encode}
os.getComputerID=function() return 17 end
os.version=function() return "Mock CraftOS" end
os.epoch=function() H.serial=H.serial+1 return 1000000+H.serial end
os.startTimer=function(delay) H.serial=H.serial+1 H.timers[H.serial]=H.time+delay return H.serial end
os.cancelTimer=function(id) H.timers[id]=nil end
os.queueEvent=function(...) H.events[#H.events+1]=table.pack(...) end
os.pullEventRaw=function(filter)
    if H.ctx and H.ctx.process.current then return coroutine.yield(filter) end
    if #H.events>0 then return table.unpack(table.remove(H.events,1)) end
    local id,first
    for timer,deadline in pairs(H.timers) do
        if not first or deadline<first then id,first=timer,deadline end
    end
    assert(first and first<120,"Mock clock exhausted")
    H.time=first
    H.timers[id]=nil
    return "timer",id
end
os.pullEvent=function(filter)
    local t=table.pack(coroutine.yield(filter))
    if t[1]=="terminate" then error("Terminated",0) end
    return table.unpack(t,1,t.n)
end
os.reboot=function() H.reboots=H.reboots+1 end
sleep=function() end
local function capture(...)
    local t={...}
    for _,x in ipairs(t) do H.printed[#H.printed+1]=tostring(x) end
end
H.report=print
print,write,printError=capture,capture,capture
function read(mask)
    assert(#H.input>0,"No scripted input")
    local s=table.remove(H.input,1)
    if type(s)=="function" then return s() end
    return s
end
function loadfile(path)
    if path:sub(1,1)~="/" then return rawload(path) end
    local data=H.disk[clean(path)]
    if not data then return nil,"Missing "..path end
    local f=assert(load(data,"@"..path))
    if path:match("/init/init.lua$") then return function(D) H.ctx=D return f(D) end end
    return f
end
colors={white=1,black=32768,cyan=512,lime=32,orange=2}
term={getSize=function() return 51,19 end,isColor=function() return true end,
    setCursorBlink=function() end,getCursorBlink=function() return false end,
    getTextColor=function() return 1 end,getBackgroundColor=function() return 32768 end}
peripheral={getNames=function() return {} end,getType=function() return nil end}
function H.response(s,code,headers)
    local at=1
    return {getResponseCode=function() return code or 200 end,
        getResponseHeaders=function() return headers or {} end,
        read=function(n)
            if at>#s then return nil end
            local v=s:sub(at,at+n-1)
            at=at+#v
            return v
        end,
        close=function() H.closed=(H.closed or 0)+1 end}
end
return H
