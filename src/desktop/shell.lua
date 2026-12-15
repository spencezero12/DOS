local D=...
local G,T,M=D.ext("dpx"),D.ext("dgtk"),D.ext("dwm")
local walls,themes=D.ext("dde-wallpapers"),D.ext("dde-themes")
local K=D.process
local min,max,floor=math.min,math.max,math.floor
local S={}
local entries={
    {"terminal","Terminal","dos-terminal"},{"files","Files","dos-files"},{"editor","Editor","dos-editor"},
    {"browser","Browser","dos-browser"},{"discord","Discord","dos-discord"},{"media","Music","dos-media-player"},
    {"viewer","Photos","dos-image-viewer"},{"software","Software","dos-software-center"},
    {"settings","Settings","dos-settings"},{"tasks","Processes","dos-task-manager"},
    {"devices","Devices","dos-task-manager"},{"perf","Performance","dos-task-manager"},
    {"log","System log","dos-task-manager"},{"users","Users","dos-settings"},{"network","Network","dos-settings"},
    {"mixer","Mixer","dos-media-player"},{"calc","Calculator"},{"calendar","Calendar"},{"clock","Clock"},
    {"reader","Text reader"},{"help","Help"}
}
local function simple(w,arg)
    local name=w.name
    local field=T.field("")
    local scroll,value=0,""
    local function readFile(path) value=D.fs.read(w.p,path) scroll=0 end
    if name=="calendar" then value=D.commands.calendar.fn(w.p,{})
    elseif name=="reader" then if arg then readFile(arg) else w:picker(".",readFile) end
    elseif name=="help" then value="DOS / DDE\nF1  Menu    F2  Terminal\nF3  Files   F4  Editor\nF5  Switch  F6  Workspace\nF7  Tile    F8  Minimize\nF9  Max     F10 Close\nF11 Full    F12 DSH\nRight-click a title for options.\nMove with the title. Drag / to resize.\nUse Settings for wallpaper and autostart." end
    return {draw=function(ui)
        if name=="clock" then
            ui:label(2,2,os.date("!%H:%M:%S UTC"),"3")
            ui:label(2,4,os.date("!%Y-%m-%d"))
        elseif name=="calc" then
            field:draw(ui,1,2,ui.w)
            ui:label(1,4,"= "..value,"3")
            ui:label(1,ui.h,"Enter to calculate","8")
        else
            local lines=D.tui.wrap(value,ui.w-1)
            scroll=ui:list(1,1,ui.w,ui.h,lines,scroll)
        end
    end,event=function(e,k,x,y,double,mods)
        if name=="calc" then
            if e=="key" and k==keys.enter then value=D.commands.calc.fn(w.p,{field.value}):gsub("\n","")
            else field:edit(e,k,mods,w.wm.clip) end
        elseif e=="mouse_scroll" then scroll=scroll+k
        elseif e=="key" then scroll=scroll+(k==keys.down and 1 or k==keys.up and -1 or 0) end
    end,tick=name=="clock" and function() value=os.clock() end or nil}
end
local function setup(m)
    for _,v in ipairs(entries) do
        m.apps[v[1]]={title=v[2],pkg=v[3],create=not v[3] and simple or nil}
    end
    m.safe=m.safe or false
    function m:save()
        if not self.safe then D.savePreferences(self.p,self.conf) end
    end
    function m:background()
        self:resetPointer()
        local t=self.target
        local mono=not t.isColor() or self.conf.theme=="mono"
        local colors=D.copy(themes[self.conf.theme] or themes.night)
        if not mono then for slot,rgb in pairs(self.conf.palette) do colors[slot]=rgb end end
        if t.isColor() then
            for i,c in ipairs(colors) do
                local r,g,b=G.rgb(c)
                t.setPaletteColor(2^(i-1),r/255,g/255,b/255)
            end
        end
        self.pal=mono and {{255,255,255},{0,0,0}} or G.palette(colors)
        self.mono=mono
        local before=os.epoch("utc")
        local ok,back=pcall(walls.make,self.p,self.w,self.h,self.conf,self.space,self.pal,mono)
        if not ok then self:notify("Wallpaper unavailable") back=G.canvas(self.w,self.h) end
        self.wall,self.output.front=back,{}
        self.output.stats.convert=os.epoch("utc")-before
        self:wake()
    end
    function m:workspace(n)
        self.space=n self:background()
        for _,w in ipairs(self.windows) do if w.space==n and w.deferred and not w.hidden then w:refresh() end end
    end
    function m:windowMenu(w)
        self.menu={pos=1,items={
            {"Minimize",function() w.hidden=true end},{"Maximize",function() w:expand(false) end},
            {"Full screen",function() w:expand(true) end},{"Next desktop",function() w.space=w.space%3+1 end},
            {"Close",function() self:close(w) end},{"Force stop",function() self:close(w,true) end}}}
        self:wake()
    end
    function m:launcher()
        self.menu=nil
        local items={}
        for _,v in ipairs(entries) do
            local app=v[1]
            if not v[3] or D.has(v[3]) then items[#items+1]={v[2],function() self:open(app) end} end
        end
        for _,v in ipairs({{"Tile windows",function() self:tile() end},{"Next desktop",function() self:workspace(self.space%3+1) end},
            {"Power",function() self:power() end},{"Return to DSH",function() self.alive=false end}}) do items[#items+1]=v end
        self.menu={items=items,pos=1}
        self:wake()
    end
    function m:power()
        self.menu={pos=1,items={{"Return to DSH",function() self.alive=false end},
            {"Log out",function() self.logout=true self.alive=false end}}}
        if self.p.u.uid==0 then
            for _,action in ipairs({"reboot","shutdown"}) do
                self.menu.items[#self.menu.items+1]={action,function() D.exit=action self.alive=false end}
            end
        end
        self:wake()
    end
    function m:saveSession()
        self.conf.session={}
        for _,w in ipairs(self.windows) do
            if not w.crash and self.apps[w.name] and not w.custom then
                self.conf.session[#self.conf.session+1]={name=w.name,space=w.space,x=w.x,y=w.y,
                    w=w.w,h=w.h,hidden=w.hidden or false}
            end
        end
        self:save()
    end
end
local function button(m,a,x,y,text,fn,fg,bg)
    G.put(a,x,y,text,fg or "0",bg or "e")
    m.hits[#m.hits+1]={x=x,y=y,last=x+#text-1,fn=fn}
end
local function compose(m)
    local active=m:active()
    local full=active and active.full
    local base=G.canvas(m.w,m.h)
    G.overlay(base,m.wall,1,1)
    m.hits={}
    if m.conf.icons and not full then
        local pos=3
        local step=m.h>=13 and 2 or 1
        for _,item in ipairs({{"terminal",">_ Shell"},{"files","[] Files"},{"browser","@  Web"},{"discord","#  Chat"},{"media","~  Music"}}) do
            if pos<m.h and D.has(m.apps[item[1]].pkg) then
                button(m,base,2,pos,item[2],function() m:open(item[1]) end,"0","f")
                pos=pos+step
            end
        end
    end
    local a=m:compose(base,full)
    if not full then
        if m.conf.panel then
            G.put(a,1,1,(" "):rep(m.w),"0","e")
            button(m,a,1,1," DOS ",function() m:launcher() end,"f","3")
            button(m,a,7,1,"D"..m.space,function() m:workspace(m.space%3+1) end,"a")
            if m.w>=34 then
                button(m,a,11,1,"P:"..#D.sorted(K.tasks),function() m:open("tasks") end,"8")
                button(m,a,m.w-19,1,D.net.enabled and http and "NET" or "OFF",function() m:open("network") end,"9")
                local vol=D.audio and (D.audio.muted and "MUT" or "V"..D.audio.volume) or "--"
                button(m,a,m.w-15,1,vol,function() m:open("mixer") end,"5")
            end
            button(m,a,m.w-9,1,os.date("!%H:%M"),function() m:open("calendar") end)
            button(m,a,m.w-2,1," X ",function() m:power() end,"6")
        end
        G.put(a,1,m.h,(" "):rep(m.w),"0","e")
        local x=1
        local step=max(3,min(12,floor((m.w-4)/max(1,#m.windows))))
        for _,w in ipairs(m.windows) do
            if w.space==m.space and x+step<=m.w-2 then
                button(m,a,x,m.h,((w.hidden and "_" or " ")..w.title):sub(1,step-1),function()
                    if w==m:active() then w.hidden=true else m:focus(w) end
                end,w==active and "f" or "0",w==active and "3" or "7")
                x=x+step
            end
        end
        button(m,a,m.w-2,m.h," + ",function() m:launcher() end,"3")
    end
    local notice=m.notifications[#m.notifications]
    if notice and notice.untilTime>os.clock() then
        G.put(a,1,m.h-1,notice.text:sub(1,m.w),"f","4")
    end
    if m.menu then
        local menu=m.menu
        local limit=m.h-3
        local first=max(1,menu.pos-limit+1)
        menu.first=first
        G.put(a,1,1,(" Programs %d/%d "):format(menu.pos,#menu.items),"f","3")
        for i=first,min(#menu.items,first+limit-1) do
            local s=menu.items[i][1]
            G.put(a,1,2+i-first,(" "..s..(" "):rep(19)):sub(1,19),menu.pos==i and "f" or "0",menu.pos==i and "3" or "d")
        end
        G.put(a,1,m.h-1," ^ Up    | v Down  ","0","7")
    end
    if not m.target.isColor() then
        for j=1,a.h do
            local r=a[j]
            local bg=r[3]:gsub(".",function(c) return (c=="3" or c=="4") and "0" or "f" end)
            if j==1 or j==m.h or r[3]:find("[^f]") then
                r[2],r[3]=bg:gsub(".",function(c) return c=="0" and "f" or "0" end),bg
            end
        end
    end
    if notice and notice.untilTime>os.clock() then m.slide=nil end
    return a
end
local function paint(m)
    local before=os.epoch("utc")
    if m.resize then
        if not m.resize.closed then m.resize:refresh() end
        m.resize,m.slide=nil,nil
    end
    local a,region
    if m.motion and m.slide and m.slide.w==m:active() and not m.menu then a,region=m:moveFrame()
    else a=compose(m) end
    local stats=m.output.stats
    stats.compose=os.epoch("utc")-before
    m.output:present(a,m.inputAt,region)
    local finish=os.epoch("utc")
    local d=m.dfr
    d.composed=d.composed+1
    if finish-d.since>=1000 then
        stats.composed=d.composed*1000/(finish-d.since)
        d.composed,d.since=0,finish
    end
    local elapsed=finish-before
    if d.target~=m.conf.fps then d.target,d.hz=m.conf.fps,m.conf.fps end
    if elapsed>1000/d.hz then
        d.hz=max(10,floor(d.hz*.72)) d.cool=0
    elseif elapsed<650/d.hz then
        d.cool=d.cool+1
        if d.cool>=8 then d.hz=min(d.target,d.hz+5) d.cool=0 end
    end
    stats.target=d.hz
    m.dirty,m.inputAt,m.motion=false,nil,nil
    return finish
end
local function indicators(m)
    local q=m.notifications[#m.notifications]
    return table.concat({os.date("!%H:%M"),#D.sorted(K.tasks),D.net.enabled and http and 1 or 0,
        D.audio and (D.audio.muted and -1 or D.audio.volume) or -2,
        q and q.untilTime>os.clock() and q.untilTime or 0},":")
end
local function input(m,e,k,x,y)
    local active=m:active()
    local touch=e=="monitor_touch"
    local mods=m.mods
    if e=="monitor_touch" then
        if k~=m.side then return end
        e,k="mouse_click",1
    elseif m.side and e:match("^mouse") then return end
    if e=="key" or e=="key_up" then
        local down=e=="key"
        if k==keys.leftAlt or k==keys.rightAlt then mods.alt=down return end
        if k==keys.leftCtrl or k==keys.rightCtrl then mods.ctrl=down return end
        if k==keys.leftShift or k==keys.rightShift then mods.shift=down return end
        if not down then return end
        if k==keys.f12 then m.alive=false return end
        if k==keys[m.conf.menuKey] or k==keys.leftSuper then
            if m.menu then m.menu=nil else m:launcher() end
            return
        end
    end
    if m.menu then
        local menu=m.menu
        local select
        if e=="key" then
            if k==keys.escape then m.menu=nil
            elseif k==keys.up then menu.pos=(menu.pos-2)%#menu.items+1
            elseif k==keys.down then menu.pos=menu.pos%#menu.items+1
            elseif k==keys.enter then select=menu.pos end
        elseif e=="mouse_scroll" then menu.pos=max(1,min(#menu.items,menu.pos+k))
        elseif e=="mouse_click" then
            if y==m.h-1 and x<=19 then menu.pos=(menu.pos-1+(x<10 and -1 or 1))%#menu.items+1
            elseif x<=19 and y>=2 then select=(menu.first or 1)+y-2
            else m.menu=nil end
        end
        if select then
            m.menu=nil
            if menu.items[select] then menu.items[select][2]() end
        end
        return
    end
    if e=="key" then
        if k==keys.f5 or (mods.alt and k==keys.tab) then m:cycle() return end
        if k==keys.f6 then m:workspace(m.space%3+1) return end
        if k==keys.f7 then m:tile() return end
        if active then
            if k==keys.f8 then active.hidden=true return end
            if k==keys.f9 or k==keys.f11 then active:expand(k==keys.f11) return end
            if k==keys.f10 or (k==keys.f4 and mods.alt) then m:close(active) return end
        end
        if mods.ctrl and mods.alt and k==keys.d then
            for _,w in ipairs(m.windows) do if w.space==m.space then w.hidden=true end end
            return
        end
        if k==keys[m.conf.terminalKey] or (mods.ctrl and mods.alt and k==keys.t) then m:open("terminal") return end
        if k==keys.f3 then m:open("files") return end
        if k==keys.f4 then m:open("editor") return end
    end
    if e:match("^mouse") then
        local now=os.epoch("utc")
        local twice=false
        if e=="mouse_click" then
            twice=m.x==x and m.y==y and now-(m.clickTime or 0)<=m.conf.double
            m.x,m.y,m.clickTime=x,y,now
        end
        local handled=m:pointer(e,k,x,y,twice)
        if touch then m.drag,m.capture=nil,nil end
        if handled then return end
        if e=="mouse_click" then
            if k==2 then m:launcher() return end
            for _,h in ipairs(m.hits or {}) do if y==h.y and x>=h.x and x<=h.last then h.fn() return end end
        end
    elseif active and (e=="char" or e=="key" or e=="paste") then active:send(e,k,x,y,false,D.copy(mods)) end
end
local function loop(m)
    setup(m)
    if not m.safe and D.has("das") then D.ext("das").start(m.p) end
    m:background()
    if m.conf.restore then
        for _,v in ipairs(m.conf.session) do if m.apps[v.name] then m:open(v.name,nil,v) end end
    end
    local pulse=K.timer(m.p,1)
    local tick,minute=nil,0
    m.dfr={target=m.conf.fps,hz=m.conf.fps,cool=0,composed=0,since=os.epoch("utc")}
    local last=paint(m)
    local previous=indicators(m)
    while m.alive and not D.exit do
        local e,k,x,y=os.pullEventRaw()
        local urgent=false
        if e=="terminate" then break
        elseif e=="peripheral_detach" and k==m.side then break
        elseif e=="dde_redraw" then m.pending=false urgent=m.inputAt~=nil
        elseif e=="timer" and k==tick then tick=nil
        elseif e=="timer" and k==pulse then
            pulse=K.timer(m.p,1)
            minute=minute+1
            local top=m:active()
            for i=#m.windows,1,-1 do
                local w=m.windows[i]
                local visible=not w.hidden and w.space==m.space
                if w.app and w.app.tick and (w.app.live or (visible and (top==w or not m.drag))) then w:send("pulse") end
                if not K.tasks[w.task.pid] and not w.crash then w.crash="Stopped" w:draw() end
            end
            if m.conf.rotate and m.dfr.hz==m.dfr.target and not m.drag and minute%60==0 then
                local a=m.conf.walls[m.space]
                m.conf.walls[m.space]=a=="dusk" and "tide" or a=="tide" and "plum" or "dusk"
                m:background()
            end
            local status=indicators(m)
            if status~=previous then m.dirty,m.slide=true,nil end
            if os.epoch("utc")-last>=1000 then
                local stats=m.output.stats
                stats.composed,stats.fps,stats.visible=0,0,0
            end
        elseif (e=="term_resize" and not m.side) or (e=="monitor_resize" and k==m.side) then
            m.w,m.h=m.target.getSize()
            if m.w<22 or m.h<10 then break end
            m.resize=nil
            for _,w in ipairs(m.windows) do
                if w.restore then
                    w:geometry(1,2,m.w,m.h-3)
                    if w.full then w.y,w.h=1,m.h-1 end
                else w:geometry(w.x,w.y,w.w,w.h) end
            end
            m:background()
        elseif e=="key" or e=="key_up" or e=="char" or e=="paste" or e=="monitor_touch" or e:match("^mouse") then
            local menu=m.menu
            urgent=e~="mouse_drag" or not m.drag or not m.drag.seen
            if e=="mouse_drag" and m.drag then m.drag.seen=true end
            if e~="key_up" then m.inputAt=os.epoch("utc") end
            local ok,why=pcall(input,m,e,k,x,y)
            if not ok then m:notify(why) end
            if menu or m.menu or (e=="key" and (k==keys.f8 or (m.mods.ctrl and m.mods.alt)))
                or ((e=="mouse_click" or e=="monitor_touch") and y==m.h) then m.dirty,m.slide=true,nil end
        end
        if not m.dirty and (e=="mouse_up" or e=="mouse_drag") then m.inputAt=nil end
        if m.dirty and m.alive then
            local wait=1/m.dfr.hz-(os.epoch("utc")-last)/1000
            if urgent or wait<=0 then
                if tick then os.cancelTimer(tick) K.timers[tick]=nil tick=nil end
                if not (m.motion and m.slide) then previous=indicators(m) end
                last=paint(m)
            elseif not tick then tick=K.timer(m.p,wait) end
        end
    end
    for _,id in pairs({tick,pulse}) do os.cancelTimer(id) K.timers[id]=nil end
    m:saveSession()
end
function S.run(p,conf,side,safe)
    if side then assert(peripheral.getType(side)=="monitor","Expected monitor") end
    local t=side and peripheral.wrap(side) or term.current()
    local fg,bg,blink=t.getTextColor(),t.getBackgroundColor(),t.getCursorBlink()
    local pal,scale={},side and t.getTextScale()
    if t.isColor() then for i=0,15 do pal[i]={t.getPaletteColor(2^i)} end end
    local m
    local ok,why=pcall(function()
        if side then t.setTextScale(.5) end
        m=M.new(p,t,conf)
        m.side,m.safe=side,safe
        D.desktop=m
        t.setCursorBlink(false)
        loop(m)
    end)
    D.desktop=nil
    if m then
        m.alive=false
        for i=#m.windows,1,-1 do pcall(m.close,m,m.windows[i],true) end
        m.clip={}
        if m.logout then p.logout=true end
    end
    pcall(function()
        for i,v in pairs(pal) do t.setPaletteColor(2^i,table.unpack(v)) end
        if scale then t.setTextScale(scale) end
        t.setTextColor(fg) t.setBackgroundColor(bg) t.setCursorBlink(blink) t.clear() t.setCursorPos(1,1)
    end)
    if not ok then error(why,0) end
end
return S
