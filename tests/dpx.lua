local D={process={},pause=function() end}
local rawclock=os.clock
if not os.epoch then os.epoch=function() return math.floor(rawclock()*1000) end end
assert(loadfile("src/apps/image.lua"))(D)
local G=assert(loadfile("src/graphics/dpx.lua"))(D)
local calls,cells=0,0
local screen={getSize=function() return 51,19 end,isColor=function() return true end,
    setCursorPos=function() end,setPaletteColor=function() end,blit=function(s,f,b)
        assert(#s==#f and #f==#b) cells=cells+#s calls=calls+1
    end}
local s=G.createSurface(102,57)
s:clip(5,5,5,5) s:fillRect(1,1,10,10,0xff0000)
assert(s:getPixel(4,6)==0 and s:getPixel(5,6)==0xff0000)
s:clip() s:setPixel(5,6,0,0.5)
assert(s:getPixel(5,6)==0x800000)
s:gradient(0x191820,0x9278b5) s:text(2,2,"DOS",0xffffff)
s:circle(30,25,10,0xff0000,true) s:curve(2,10,60,50,90,37,0xffffff)
s:polygon({{1,1},{5,5},{10,1}},0xff00)
local tiny=G.createSurface(2,2)
tiny:fillRect(2,1,1,2,0xffffff)
assert(tiny:sample(1.5,1.5,"bilinear",1,1)==0x808080)
assert(tiny:sample(1.5,1.5,"area",2,2)==0x808080)
s:sprite(tiny,40,2,20,20,{angle=0.5,mask=tiny})
local begin=rawclock()
D.image.draw(screen,s.w,s.h,s.rows)
D.image.draw(screen,s.w,s.h,s.rows)
local baseline=rawclock()-begin
assert(cells==1938)
local opts={adaptive=true}
local out=G.output(screen)
begin=rawclock()
assert(out:render(s,opts).changed==969)
assert(out:render(s,opts).changed==0)
local elapsed=rawclock()-begin
s:fillRect(1,1,2,3,0xffffff)
local stats=out:render(s,opts)
assert(stats.changed<=1)
for _,mode in ipairs({"ordered","floyd"}) do
    local t=G.convert(s,16,8,{{255,255,255},{0,0,0}},{dither=mode,mono=true,filter="area"})
    assert(#t[8][1]==16)
end
local maxSurface=G.createSurface(800,600) maxSurface:release()
assert(not pcall(G.createSurface,801,600))
local cache=G.cache(10)
cache:put("a",12,7) cache:put("b",1,5)
assert(not cache:get("a") and cache:get("b")==1)
print(("PASS DPX. Two static frames: old 1938 cells %.4fs, DPX 969 cells %.4fs. One-cell edit %d"):format(baseline,elapsed,stats.changed))

-- Exhaust every binary 2x3 pattern, including the implicit sixth bit.
local pal={{0,0,0},{255,255,255}}
for n=0,63 do
    local s={}
    for i=1,6 do s[i]=pal[1+math.floor(n/2^(i-1))%2] end
    local c,f,b=D.image.cell(s,pal,true)
    for i=1,6 do
        local ink=math.floor((c:byte()-128)/2^(i-1))%2==1 and f or b
        assert(pal[tonumber(ink,16)+1]==s[i])
    end
end
print("PASS all 64 two-ink tiles")
-- Fixed three-colour patches, two output inks. Measure reconstructed luma error.
local shades={}
for i=0,3 do shades[i+1]={i*85,i*85,i*85} end
local old,new=0,0
for a=0,240,16 do for b=0,240,16 do
    local s={{a,a,a},{b,b,b},{32,32,32},{a,a,a},{b,b,b},{192,192,192}}
    local function errorSum(quality)
        local c,f,g=D.image.cell(s,shades,quality)
        local e=0
        for i=1,6 do
            local ink=math.floor((c:byte()-128)/2^(i-1))%2==1 and f or g
            e=e+(shades[tonumber(ink,16)+1][1]-s[i][1])^2
        end
        return e
    end
    local x,y=errorSum(false),errorSum(true)
    assert(y<=x)
    old,new=old+x,new+y
end end
assert(new<old)
print("PASS 256 grey patches, squared error",old,new)
