local D=...
local G=D.ext("dpx")
return function(w,arg)
    local m,p=w.wm,w.p
    local src,name,cache,key,mode
    mode="fit"
    local function open(path)
        local data=path:match("^https?://") and D.net.request(path,524288) or D.fs.read(p,path)
        src=G.image(data)
        name,cache=path,nil
    end
    local function choose() w:picker(".",open) end
    if arg then open(arg) end
    local function wallpaper()
        assert(name and not name:match("^https?://"),"Save the image locally first")
        m.conf.walls[m.space]=D.fs.resolve(p,name)
        m.conf.fit=mode
        m:background() m:save()
    end
    local function fit()
        local modes={"fit","fill","center","stretch","tile"}
        w:menu("Scale",modes,function(i) mode=modes[i] cache=nil end)
    end
    return {draw=function(ui)
        ui:bar(1,{{"Open",choose},{"Fit",fit},{"Wall",wallpaper},{"URL",function() w:ask("Image URL","https://",open) end}})
        if not src then ui:label(1,3,"Open a PNG, BMP, PPM or NFP","8") return end
        local nextKey=table.concat({ui.w,ui.h,m.conf.theme,tostring(m.pal),m.conf.dither,m.conf.filter},":")
        if key~=nextKey or not cache then
            local s=G.createSurface(ui.w*2,(ui.h-2)*3)
            s:fit(src,mode,m.conf.filter)
            cache=G.convert(s,ui.w,ui.h-2,m.pal,{mono=m.mono,dither=m.conf.dither})
            key=nextKey
        end
        G.overlay(ui.buf,cache,1,2)
        ui:label(1,ui.h,src.w.."x"..src.h.." | "..mode.." | "..name,"9")
    end}
end
