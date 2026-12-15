local D=...
local V=D.fs
local function style(s,ext)
    local colors={}
    for i=1,#s do colors[i]="0" end
    local function mark(pattern,c)
        local start=1
        while start<=#s do
            local a,b=s:find(pattern,start)
            if not a then break end
            for i=a,b do colors[i]=c end
            start=b+1
        end
    end
    mark("%d+","4")
    if ext=="lua" or ext=="dsh" then
        for word in ("function local if then else end for do return true false echo export fn repeat"):gmatch("%S+") do
            mark("%f[%w_]"..word.."%f[^%w_]","a")
        end
        mark("%$[%w_]+","9")
    elseif ext=="json" then mark("[{}:,]","9")
    else mark("^[%w_.%-]+%s*=","9") end
    mark('"[^"]*"',"5") mark("'[^']*'","5")
    if ext=="lua" then mark("%-%-.*","8") elseif ext~="json" then mark("#.*","8") end
    return table.concat(colors)
end
return function(w,arg)
    local p=w.p
    local tabs,t={},nil
    local draft=p.u.home.."/.draft-"..w.id
    local function add(path,body)
        assert(#tabs<6,"Six tabs maximum")
        local data=body or (path and V.read(p,path) or "")
        assert(#data<=32768 and not data:find("%z"),"Text limit 32 KiB")
        t={s=data,path=path,pos=0,undo={},redo={},dirty=body~=nil}
        tabs[#tabs+1]=t
    end
    add(arg)
    local function backup()
        local data={}
        for _,v in ipairs(tabs) do if v.dirty then data[#data+1]={path=v.path,s=v.s} end end
        if #data>0 then V.write(p,draft,textutils.serialize(data,{compact=true}))
        elseif V.exists(p,draft) then V.remove(p,draft) end
    end
    if V.exists(p,draft) then
        w:confirm("Restore unsaved tabs?",function()
            local data=assert(textutils.unserialize(V.read(p,draft)))
            tabs={}
            for _,entry in ipairs(data) do add(entry.path,entry.s) end
        end)
    end
    local function save(as)
        local function commit(path)
            V.write(p,path,t.s)
            t.path,t.dirty=path,false
            backup() w.wm:notify("Saved "..path)
        end
        if t.path and not as then commit(t.path)
        else
            w:ask("Save as",t.path or "",function(path)
                if V.exists(p,path) then w:confirm("Replace file?",function() commit(path) end) else commit(path) end
            end)
        end
    end
    local function range() return math.min(t.pos,t.mark or t.pos),math.max(t.pos,t.mark or t.pos) end
    local function insert(s)
        local a,b=range()
        assert(#t.s+#s+a-b<=32768,"Text limit 32 KiB")
        t.undo[#t.undo+1]={t.s,t.pos}
        if #t.undo>12 then table.remove(t.undo,1) end
        t.redo={}
        t.s,t.pos,t.mark=t.s:sub(1,a)..s..t.s:sub(b+1),a+#s,nil
        t.dirty,t.changed=true,true
    end
    local function history(from,to)
        local old=table.remove(from)
        if old then
            to[#to+1]={t.s,t.pos}
            t.s,t.pos,t.mark,t.dirty,t.changed=old[1],old[2],nil,true,true
        end
    end
    local function search(replace)
        w:ask("Find",t.search or "",function(q)
            assert(q~="","Empty text")
            t.search=q
            local a,b=t.s:find(q,t.pos+1,true)
            if not a then a,b=t.s:find(q,1,true) end
            assert(a,"No match")
            t.mark,t.pos=a-1,b
            if replace then w:ask("Replace with","",insert) end
        end)
    end
    local function menu()
        w:menu("Editor",{"New tab","Open","Save","Save as","Find","Replace","Undo","Redo","Close tab"},function(i)
            if i==1 then add() elseif i==2 then w:picker(".",add)
            elseif i<=4 then save(i==4) elseif i<=6 then search(i==6)
            elseif i==7 then history(t.undo,t.redo) elseif i==8 then history(t.redo,t.undo)
            else
                local function close()
                    for j,v in ipairs(tabs) do if v==t then table.remove(tabs,j) break end end
                    t=tabs[1] or nil
                    if not t then add() end
                    backup()
                end
                if t.dirty then w:confirm("Discard changes?",close) else close() end
            end
        end)
    end
    local function draw(ui)
        ui:bar(1,{{"File",menu},{"Save",function() save() end},{"Find",function() search() end},
            {"Undo",function() history(t.undo,t.redo) end},{"Redo",function() history(t.redo,t.undo) end}})
        local names,index={},1
        for i,v in ipairs(tabs) do
            names[i]=(v.dirty and "*" or "")..(v.path or "new"):match("[^/]+$")
            if v==t then index=i end
        end
        ui:tabs(2,names,index,function(i) t=tabs[i] end)
        local lines=D.lines(t.s.."\n")
        local prev=t.s:sub(1,t.pos)
        local _,line=prev:gsub("\n","")
        local col=#prev:match("[^\n]*$")
        line=line+1
        local top=math.max(1,line-ui.h+4)
        local skip=math.max(0,col-ui.w+6)
        local a,b=range()
        local pos=0
        for i,s in ipairs(lines) do
            if i>=top and i<=top+ui.h-4 then
                local y=3+i-top
                local visible=(s.." "):sub(skip+1,skip+ui.w-4)
                ui:label(1,y,("%3d "):format(i%1000),"8")
                local bg={}
                for j=1,#visible do
                    local n=pos+skip+j
                    bg[j]=(n>a and n<=b) and "b" or "d"
                end
                ui:label(5,y,visible,style(visible,(t.path or ""):match("%.(%w+)$")),table.concat(bg))
                if i==line then ui:label(5+col-skip,y,(s.." "):sub(col+1,col+1),"f","3") end
                local start=pos
                ui:area(5,y,ui.w-4,1,function(_,x) t.pos=start+math.min(#s,skip+x-5) t.mark=nil end)
            end
            pos=pos+#s+1
        end
        ui:label(1,ui.h,("L%d C%d  %d bytes"):format(line,col+1,#t.s),"9")
    end
    local function event(e,k,_,_,_,mods)
        if e=="paste" or e=="char" then insert(k)
        elseif e=="key" then
            local a,b=range()
            local before=t.s:sub(1,t.pos)
            local start=t.pos-#before:match("[^\n]*$")
            local finish=(t.s:find("\n",t.pos+1,true) or #t.s+1)-1
            if mods.ctrl then
                if k==keys.s then save()
                elseif k==keys.a then t.mark,t.pos=0,#t.s
                elseif k==keys.c or k==keys.x then w.wm.clip.text=t.s:sub(a+1,b) if k==keys.x then insert("") end
                elseif k==keys.v then insert(w.wm.clip.text or "")
                elseif k==keys.z then history(t.undo,t.redo)
                elseif k==keys.y then history(t.redo,t.undo)
                elseif k==keys.f then search() end
            elseif k==keys.enter then insert("\n"..before:sub(start+1):match("^[ \t]*"))
            elseif k==keys.tab then insert("    ")
            elseif k==keys.backspace or k==keys.delete then
                if a==b then t.mark=math.max(0,math.min(#t.s,t.pos+(k==keys.backspace and -1 or 1))) end
                insert("")
            else
                t.mark=mods.shift and (t.mark or t.pos) or nil
                if k==keys.home then t.pos=start elseif k==keys["end"] then t.pos=finish
                elseif k==keys.left then t.pos=math.max(0,t.pos-1)
                elseif k==keys.right then t.pos=math.min(#t.s,t.pos+1)
                elseif k==keys.up and start>0 then
                    local prev=start-1-#before:sub(1,start-1):match("[^\n]*$")
                    t.pos=math.min(start-1,prev+t.pos-start)
                elseif k==keys.down and finish<#t.s then
                    t.pos=math.min((t.s:find("\n",finish+2,true) or #t.s+1)-1,finish+1+t.pos-start)
                end
            end
        end
    end
    return {draw=draw,event=event,tick=function()
        for _,v in ipairs(tabs) do if v.changed then backup() v.changed=false break end end
    end,beforeClose=function()
        for _,v in ipairs(tabs) do if v.dirty then w:confirm("Keep draft and close?",function() backup() w:close() end) return end end
        w:close()
    end,dispose=function() for _,v in ipairs(tabs) do if v.dirty then backup() break end end end}
end
