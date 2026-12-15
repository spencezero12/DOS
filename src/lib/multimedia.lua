-- SDK bindings deliberately retain the caller's VFS identity. Window clients only
-- receive a drawing facade. Native package loaders and the host term stay private.
local D=...
function D.extendSdk(p,api)
    local function desktop()
        local m=assert(D.desktop,"Start DDE and run this app in Terminal")
        assert(m.alive and m.p.u.uid==p.u.uid,"Different desktop user")
        return m
    end
    local function gfx() return D.ext("dpx") end
    local output,options=nil,{filter="area"}
    api.gfx={
        createSurface=function(...) return gfx().createSurface(...) end,
        present=function(s)
            assert(not D.desktop and p.pid==D.process.focus,"Use ui:image inside DDE")
            output=output or gfx().output(term.current())
            return D.copy(output:render(s,options))
        end
    }
    api.display={size=function(mode)
        return gfx().resolution(D.desktop and desktop().target or term,mode)
    end}
    api.image={load=function(path) return gfx().image(D.fs.read(p,path)) end,
        decode=function(bytes) return gfx().image(bytes) end}
    api.gui={layout=function(...) return D.ext("dgtk").layout(...) end}
    api.input={key=function(name) return keys[name] end}
    api.clipboard={get=function() return desktop().clip.text or "" end,
        set=function(s) desktop().clip.text=tostring(s):sub(1,4096) end}
    api.notifications={show=function(s,sound) desktop():notify(tostring(s),sound==true) end}
    api.desktop={workspace=function() return desktop().space end,
        wallpaper=function(path)
            local m=desktop()
            path=D.fs.resolve(p,path)
            gfx().image(D.fs.read(p,path)):release()
            m.conf.walls[m.space]=path
            m:background()
            m:save()
        end}
    api.media={status=function() return D.ext("das").status() end}
    api.audio={open=function(path)
        local a=D.ext("das")
        local name="sdk/"..p.pid
        local channel,volume=nil,1
        local function setVolume(n)
            assert(type(n)=="number" and n>=0 and n<=1,"Volume range 0 to 1")
            volume=n
            if channel then channel.volume=n end
        end
        return {play=function()
            a.start(p)
            local stream=a.open(p,path)
            local ok,why=pcall(a.add,stream,name,0)
            if not ok then stream:close() error(why,0) end
            channel=stream setVolume(volume)
        end,setVolume=setVolume,stop=function()
            if channel and a.channels[name]==channel then channel:close() a.channels[name]=nil end
        end}
    end}
    api.window={open=function(title,draw,event)
        local m=desktop()
        assert(type(draw)=="function" and type(title)=="string","Expected title and draw callback")
        local name="sdk-"..(m.serial+1)
        local spec={title=title:gsub("%c"," "):sub(1,48)}
        spec.create=function(w)
            return {draw=function(ui)
                local view={w=ui.w,h=ui.h}
                for _,method in ipairs({"button","label","check","progress","icon","list","table","tabs","colors"}) do
                    view[method]=function(_,...) return ui[method](ui,...) end
                end
                function view:image(x,y,s,width,height)
                    local g=gfx()
                    local region=g.convert(s,math.min(ui.w,width or ui.w),math.min(ui.h,height or ui.h),
                        m.pal,{filter=m.conf.filter,dither=m.conf.dither,mono=m.mono})
                    g.overlay(ui.buf,region,x,y)
                end
                function view:ask(label,initial,callback) w:ask(label,initial,callback) end
                function view:menu(label,items,callback) w:menu(label,items,callback) end
                function view:pick(dir,callback) w:picker(dir,callback) end
                function view:close() w:close() end
                draw(view)
            end,event=event,dispose=function() m.apps[name]=nil end}
        end
        assert(#m.windows<12,"Window limit")
        m.apps[name]=spec
        local window=m:open(name)
        window.custom=true
        return window.id
    end}
end
