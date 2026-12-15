local D={pause=function() end}
assert(loadfile("src/apps/png.lua"))(D)
assert(loadfile("src/apps/image.lua"))(D)
local function file(path)
    local f=assert(io.open(path,"rb"))
    local s=f:read("*a")
    f:close()
    return s
end
for _,n in ipairs({0,1,9}) do
    local s=file("dist/test"..n..".png")
    local w,h,t=D.image.decode(s)
    assert(table.concat(t)==file("dist/test"..n..".rgb"))
    assert(not pcall(D.png,s:sub(1,-3)))
    assert(not pcall(D.png,s:sub(1,44).."X"..s:sub(46)))
    local count=0
    local screen={getSize=function() return 51,19 end,isColor=function() return true end,
        setCursorPos=function() end,setPaletteColor=function() end,blit=function(a,b,c)
            assert(#a==51 and #b==51 and #c==51) count=count+1
        end}
    D.image.draw(screen,w,h,t)
    assert(count==19)
end
local a,b={255,255,255},{0,0,0}
local c,f,g=D.image.cell({b,b,b,b,b,a},{a,b})
assert(c:byte()==159 and f=="1" and g=="0")
print("PASS PNG bytes, CRC, truncation, rendering and sextants")
-- Simulate an image session, including a cancelled one. The source is decoded once.
local count,restore,frames=0,0,0
keys={left=1,right=2,f=3,q=4}
local events={{"char","+"},{"key",keys.right},{"key",keys.f},{"key",keys.q}}
local noop=function() end
local t={isColor=function() return true end,getSize=function() return 22,10 end,
    getTextColor=function() return 1 end,getBackgroundColor=function() return 32768 end,
    getCursorBlink=function() return false end,getPaletteColor=function() return .25,.5,.75 end,
    setPaletteColor=function(_,r,g,b) if r==.25 and g==.5 and b==.75 then restore=restore+1 end end,
    setCursorPos=noop,setCursorBlink=noop,setTextColor=noop,setBackgroundColor=noop,clear=noop,
    blit=function() frames=frames+1 end}
term={current=function() return t end}
os.pullEvent=function() return table.unpack(table.remove(events,1)) end
local decode=D.image.decode
D.image.decode=function(data) count=count+1 return decode(data) end
D.image.view(file("dist/test0.png"),nil,"fast")
assert(count==1 and restore==16 and frames==40)
os.pullEvent=function() error("Cancelled") end
assert(not pcall(D.image.view,file("dist/test0.png"),nil,"quality") and restore==32)
print("PASS zoom, pan, fast/quality, one decode and palette restoration")
