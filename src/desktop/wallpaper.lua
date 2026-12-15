local D=...
local G=D.ext("dpx")
local M={cache=G.cache(120000)}
local function landscape(s,sky,low,back,front)
    s:gradient(sky,low)
    s:circle(math.floor(s.w*.74),math.floor(s.h*.34),math.max(1,math.floor(s.h*.14)),0xf1d895,true)
    for z,c in ipairs({back,front}) do
        local heights={}
        for x=1,s.w do
            heights[x]=math.floor(s.h*((z==1 and .60 or .78)+.10*math.sin(9*x/s.w+z)+.045*math.cos(20*x/s.w+z)))
        end
        -- Fill horizontal spans to avoid copying every row for every column.
        for y=math.max(1,math.floor(s.h*.45)),s.h do
            local first
            for x=1,s.w+1 do
                if heights[x] and heights[x]<=y then first=first or x
                elseif first then s:fillRect(first,y,x-first,1,c) first=nil end
            end
            if y%96==0 and D.process.current then D.pause() end
        end
    end
end
function M.make(p,w,h,conf,space,palette,mono)
    local name=conf.walls[space] or "dusk"
    local key=table.concat({p.u.uid,w,h,conf.profile or "",conf.theme,name,conf.fit,conf.mode,conf.filter,conf.dither,mono and 1 or 0},"/")
    for _,rgb in ipairs(palette) do key=key..string.char(table.unpack(rgb)) end
    local hit=M.cache:get(key)
    if hit then return hit end
    local v=G.modes[conf.mode]
    local sw,sh=w*2,h*3
    if v then
        local k=math.min(v[1]/sw,v[2]/sh)
        sw,sh=math.max(1,math.floor(sw*k)),math.max(1,math.floor(sh*k))
    end
    local s=G.createSurface(sw,sh,0x191820)
    if name=="dusk" then landscape(s,0x302b39,0x9278b5,0x575267,0x24222b)
    elseif name=="tide" then landscape(s,0x6485bf,0x71c7ca,0x302b39,0x191820)
    elseif name=="plum" then s:gradient(0x9278b5,0x191820)
    elseif name:match("^#%x%x%x%x%x%x$") then s:clear(tonumber(name:sub(2),16))
    else
        local image=G.image(D.fs.read(p,name))
        s:fit(image,conf.fit,conf.filter)
    end
    local out=G.convert(s,w,h,palette,{quality=conf.profile=="Quality",filter=conf.filter,dither=conf.dither,mono=mono})
    s:release()
    return M.cache:put(key,out,w*h*3)
end
return M
