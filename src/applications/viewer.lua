-- Keep original bytes for explicit saves. Scaling never changes the source.
local D=...
local G=D.ext("dpx")
return function(w,arg)
    local m,p=w.wm,w.p
    local src,name,cache,key,original,why
    local mode,zoom,panX,panY="fit",1,0,0
    local quality
    local function toggle()
        if quality==nil then quality=m.conf.profile~="Quality" else quality=not quality end
        cache=nil
    end
    local function filter()
        if quality==nil then return m.conf.filter end
        return quality and "area" or "nearest"
    end
    local function reset()
        cache,zoom,panX,panY=nil,1,0,0
    end
    local function open(path,bytes)
        local data=bytes or (path:match("^https?://") and D.net.request(path,524288) or D.fs.read(p,path))
        assert(#data<=524288,"Image exceeds 512 KiB")
        local ok,s=pcall(G.image,data)
        name,original=path,data
        src=ok and s or nil
        why=not ok and "Preview unavailable. Save original or convert to PNG." or nil
        reset()
    end
    local function choose() w:picker(".",open) end
    if type(arg)=="table" then open(arg.path,arg.bytes) elseif arg then open(arg) end
    local function save()
        assert(original,"Open a file first")
        local file=name:gsub("[?#].*$",""):match("([^/]+)$") or "image"
        file=file:gsub("[^%w_.%-]","_"):sub(1,96)
        if not file:match("^[%w_]") then file="image" end
        w:ask("Save original as",file,function(path)
            assert(not D.fs.exists(p,path),"Destination exists")
            D.fs.write(p,path,original)
            name=D.fs.resolve(p,path)
            m:notify("Saved "..#original.." bytes")
        end)
    end
    local function wallpaper()
        assert(src,"Preview an image first")
        assert(not name:match("^https?://"),"Save the image locally first")
        m.conf.walls[m.space]=D.fs.resolve(p,name)
        m.conf.fit=mode
        m:background() m:save()
    end
    local function fit()
        local modes={"fit","fill","center","stretch","tile"}
        w:menu("Scale",modes,function(i) mode=modes[i] reset() end)
    end
    local function magnify(step)
        if not src then return end
        if zoom==1 and step<0 then return end
        zoom=math.max(1,math.min(8,zoom*(step>0 and 2 or .5)))
        panX,panY,cache=0,0,nil
    end
    local function move(dx,dy)
        if zoom==1 then return end
        panX,panY,cache=panX+dx,panY+dy,nil
    end
    local function render(s)
        if zoom==1 then s:fit(src,mode,filter()) return end
        local scale=zoom*math.min(s.w/src.w,s.h/src.h)
        local width,height=math.max(1,math.floor(src.w*scale)),math.max(1,math.floor(src.h*scale))
        local function origin(n,size,pan)
            if n<=size then return math.floor((size-n)/2),0 end
            local center=math.floor((n-size)/2)
            local pos=math.max(0,math.min(n-size,center+pan))
            return -pos,pos-center
        end
        local x,y
        x,panX=origin(width,s.w,panX)
        y,panY=origin(height,s.h,panY)
        s:sprite(src,1+x,1+y,width,height,{filter=filter()})
    end
    return {draw=function(ui)
        ui:bar(1,{{"Open",choose},{"URL",function() w:ask("Image URL","https://",open) end},
            {"Save",save},{"Wall",wallpaper},{"Fit",fit},{"+",function() magnify(1) end},{"-",function() magnify(-1) end},{"Q",toggle}})
        if not src then
            local msg=why or "Open a PNG, BMP, PPM or NFP"
            for i,line in ipairs(D.tui.wrap(msg,ui.w)) do ui:label(1,2+i,line,"8") end
            return
        end
        local nextKey=table.concat({ui.w,ui.h,m.conf.theme,tostring(m.pal),m.conf.dither,m.conf.filter,m.conf.profile,tostring(quality)},":")
        if key~=nextKey or not cache then
            local s=G.createSurface(ui.w*2,(ui.h-2)*3)
            render(s)
            cache=G.convert(s,ui.w,ui.h-2,m.pal,{mono=m.mono,dither=quality==false and "none" or m.conf.dither,
                quality=quality==true or (quality==nil and m.conf.profile=="Quality")})
            s:release()
            key=nextKey
        end
        G.overlay(ui.buf,cache,1,2)
        local label=zoom==1 and mode or (zoom.."x / arrows")
        ui:label(1,ui.h,src.w.."x"..src.h.." | "..label..(quality==nil and " | " or quality and " HQ " or " Fast ")..name:gsub("[?#].*$",""),"9")
    end,event=function(e,k)
        if e=="mouse_scroll" then magnify(-k)
        elseif e=="char" and (k=="+" or k=="-") then magnify(k=="+" and 1 or -1)
        elseif e=="key" then
            if k==keys.left then move(-12,0) elseif k==keys.right then move(12,0)
            elseif k==keys.up then move(0,-9) elseif k==keys.down then move(0,9)
            elseif k==keys.home then reset() elseif k==keys.q then toggle() elseif k==keys.s then save() end
        end
    end}
end
