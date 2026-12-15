-- Run against either trusted installer with texlua. CPU time excludes artificial wait time.
local H,D,K,flush,dispatch,key,start=assert(loadfile("tests/desktop_env.lua"))(arg[1])
local now=0
os.epoch=function() return 1000000+now end
local function cpu() return os.clock()*1000 end
local calls,cells,frames,submits=0,0,0,0
term.blit=function(s,f,b) assert(#f==#s and #s==#b) calls=calls+1 cells=cells+#s end
local function advance(ms)
    now=now+ms H.time=H.time+ms/1000
    for _=1,128 do
        local id
        for timer,t in pairs(H.timers) do if t<=H.time then id=timer break end end
        if not id then return end
        H.timers[id]=nil
        dispatch("timer",id)
    end
    error("timer loop")
end
local t=cpu()
local m,p=start("startx")
local boot=cpu()-t
local present=m.output.present
m.output.present=function(...)
    local old=cells
    frames=frames+1
    local result=present(...)
    if cells>old then submits=submits+1 end
    return result
end
local function open(name,arg)
    local w=m:open(name,arg)
    flush()
    assert(w.ui and not w.crash,w.crash or name)
    return w
end
t=cpu()
local w=open("terminal")
local window=cpu()-t
w:geometry(4,4,27,9) flush() advance(200)
local idle=frames
for _=1,10 do advance(1000) end
idle=frames-idle
local x,y=w.x+3,w.y
dispatch("mouse_click",1,x,y) advance(100)
local buf=w.ui
cells,calls,frames,submits=0,0,0,0
local cost=0
local function instrument(fn)
    return function(...)
        local begin=cpu()
        local a,b=fn(...)
        cost=cost+cpu()-begin
        return a,b
    end
end
m.compose=instrument(m.compose)
if m.moveFrame then m.moveFrame=instrument(m.moveFrame) end
local n=400
t=cpu()
for i=1,n do
    advance(100)
    dispatch("mouse_drag",1,x+i%12,y+math.floor(i/12)%3)
end
local drag=cpu()-t
assert(w.ui==buf and frames>0 and submits>0)
H.report(("Boot %.2f ms, window %.2f ms, idle requests %d/10s, drag %.2f ms/400 inputs, %.3f ms/input, %d presents, %d visible, %.1f cells/frame, %.1f blits/frame"):format(
    boot,window,idle,drag,drag/n,frames,submits,cells/frames,calls/frames))
H.report(("DWM composition %.2f ms total"):format(cost))
dispatch("mouse_up",1,w.x+3,w.y)
m:close(w,true) flush() advance(100)
D.fs.write(p,"bench.png",H.file("dist/test0.png"))
t=cpu()
local viewer=open("viewer","bench.png")
H.report(("PNG open %.2f ms"):format(cpu()-t))
m:close(viewer,true) flush() advance(100)
http={get=function() os.pullEvent("fixture") return H.response("OK") end}
local browser=open("browser","https://web.test/")
assert(browser.busy)
local first=cells
t=cpu()
key("f2")
assert(m:active().name=="terminal" and browser.busy)
local opened=cpu()-t
local waited=0
while cells==first and waited<500 do advance(50) waited=waited+50 end
assert(cells>first)
H.report(("Terminal while HTTP pending %.2f ms to handle, %d ms simulated until blit, disk %d"):format(opened,waited,H.used()))
dispatch("fixture")
key("f12")
