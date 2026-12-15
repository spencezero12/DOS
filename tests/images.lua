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
