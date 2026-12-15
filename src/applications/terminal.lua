local D=...
local T=D.ext("dgtk")
return function(w)
    local tabs,active={},1
    local clip=w.wm.clip
    local function add()
        assert(#tabs<5,"Tab limit")
        local p=D.copy(w.p)
        p.alias,p.functions,p.env,p.history,p.jobs={},{},D.copy(w.p.env),{},{}
        active=#tabs+1
        tabs[active]={p=p,lines={"DSH | help lists commands"},field=T.field(""),scroll=0}
    end
    add()
    local function writeLine(t,s)
        for _,l in ipairs(D.lines(s)) do
            t.lines[#t.lines+1]=l:sub(1,4096)
            if #t.lines>180 then table.remove(t.lines,1) end
        end
    end
    local function command(t)
        local p,s=t.p,t.field.value
        t.field=T.field("")
        t.at=nil
        if s=="clear" then t.lines={} return end
        if s=="exit" then
            if #tabs==1 then w:close() return end
            table.remove(tabs,active) active=1 return
        end
        if s:match("^%s") or s:find("://",1,true) or s:find("discord",1,true) then
            writeLine(t,"$ [private]")
        else
            if #p.history>=80 then table.remove(p.history,1) end
            p.history[#p.history+1]=s
            writeLine(t,"$ "..s)
        end
        local sudo=s:match("^sudo%s+(.+)$")
        local function execute(proc,body)
            local out,code=D.exec(proc,body)
            if code~=0 then writeLine(t,"exit "..code) end
            writeLine(t,out)
            t.scroll=0
        end
        if sudo then
            w:admin(function(root)
                root=D.copy(root)
                root.env,root.alias,root.functions,root.jobs=D.copy(p.env),{},{},{}
                root.cwd,root.env.USER,root.env.HOME,root.env.PATH=p.cwd,"root","/root","/bin:/usr/bin"
                execute(root,sudo)
            end)
        else execute(p,s) end
    end
    local function draw(ui)
        local t=tabs[active]
        local x=1
        for i,v in ipairs(tabs) do
            x=ui:button(x,1,tostring(i),function() active=i end,i==active)
        end
        x=ui:button(x,1,"+",add)
        ui:label(x,1,t.p.cwd,"9")
        local lines=D.tui.wrap(table.concat(t.lines,"\n"),ui.w)
        local height=ui.h-2
        t.scroll=math.min(t.scroll,math.max(0,#lines-height))
        t.visible={}
        for i=1,height do
            local line=lines[math.max(0,#lines-height-t.scroll)+i] or ""
            t.visible[i]=line
            local selected=t.mark and i>=math.min(t.mark,t.last) and i<=math.max(t.mark,t.last)
            ui:label(1,i+1,(line..(" "):rep(ui.w)):sub(1,ui.w),selected and "f" or line:match("^%$") and "5" or "0",selected and "3" or "f")
        end
        ui:label(1,ui.h,"$ ","5","e")
        t.field:draw(ui,3,ui.h,ui.w-2)
    end
    local function event(e,k,x,y,_,mods)
        local t=tabs[active]
        if e=="mouse_scroll" then t.scroll=math.max(0,t.scroll-k*2)
        elseif (e=="mouse_click" or e=="mouse_drag") and y>1 and y<w.h then
            if e=="mouse_click" then t.mark=y-1 end
            t.last=y-1
        elseif e=="key" and k==keys.c and mods.ctrl and t.mark then
            clip.text=table.concat(t.visible,"\n",math.min(t.mark,t.last),math.max(t.mark,t.last))
            t.mark=nil
        elseif e=="key" and k==keys.enter then command(t)
        elseif e=="key" and k==keys.tab then
            local word=t.field.value
            for _,name in ipairs(D.sorted(D.commands)) do
                if name:sub(1,#word)==word then t.field=T.field(name.." ") break end
            end
        elseif e=="key" and (k==keys.up or k==keys.down) then
            t.at=math.max(1,math.min(#t.p.history+1,(t.at or #t.p.history+1)+(k==keys.up and -1 or 1)))
            t.field=T.field(t.p.history[t.at] or "")
        else t.field:edit(e,k,mods,clip) end
    end
    return {draw=draw,event=event,dispose=function()
        for _,t in ipairs(tabs) do for id in pairs(t.p.jobs) do
            if D.process.tasks[id] then pcall(D.process.signal,D.admin,id,"TERM") end
        end end
    end}
end
