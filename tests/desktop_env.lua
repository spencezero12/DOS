local bundle=...
local H=dofile("tests/mocks.lua")
local disk=H.disk
local noop=function() end
os.date=os.date or function(s)
    if s=="!*t" then return {year=2026,month=12,day=14} end
    return "12:00"
end
local n=0
keys=setmetatable({},{__index=function(t,k) n=n+1 t[k]=n return n end})
local writes=0
term.current=function() return term end
term.getPaletteColor=function() return 1,1,1 end
term.setPaletteColor,term.setCursorPos,term.clear=noop,noop,noop
term.setTextColor,term.setBackgroundColor=noop,noop
term.blit=function(s,f,b) assert(#s==#f and #s==#b) writes=writes+#s end
H.input={"miko","es","sam","example1","example1","example2","example2","y"}
assert(load(H.file(bundle or "dist/dos-offline.lua"),"@setup","t",_ENV))()
H.input={"sam","example2","sudo apt update","example2","sudo apt install dos-desktop-full","example2","sudo craftos","example2"}
assert(loadfile("/startup.lua"))()
local D=assert(H.ctx)
assert(D.has("dos-desktop-full") and D.exit=="craftos",table.concat(H.printed,"\n"))
D.exit=nil
local K=D.process
K.tasks,K.mail,K.timers,H.timers,H.events={},{},{},{},{}
local function flush()
    for i=1,300 do
        K.drain()
        local ready
        for timer,t in pairs(H.timers) do if t<=H.time then ready=timer break end end
        if ready then H.timers[ready]=nil K.dispatch("timer",ready)
        elseif #K.mail==0 then return end
    end
    error("Unbounded work")
end
local function dispatch(...) K.dispatch(...) flush() end
local function key(k) dispatch("key",keys[k]) end
local function start(cmd)
    local p=K.spawn(D.admin,"desktop test",function(t)
        D.users.session(t,D.users.users.sam)
        H.out,H.code=D.exec(t,cmd)
    end,true)
    flush()
    return assert(D.desktop,H.out or ("Desktop failed "..p.state)),p
end
return H,D,K,flush,dispatch,key,start,function() return writes end
