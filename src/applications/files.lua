local D=...
local V=D.fs
return function(w,arg)
    local p,m=w.p,w.wm
    local dir=V.resolve(p,arg or ".")
    local offset,selected,filter,view=0,1,"",1
    local files,labels={},{}
    local function resolve(name) return V.norm(p.cwd,dir.."/"..name) end
    local function refresh()
        local names=V.list(p,dir)
        files,labels={},{}
        for _,name in ipairs(names) do
            if name:lower():find(filter:lower(),1,true) then
                local ok,stat=pcall(V.stat,p,resolve(name),true)
                if ok then
                    files[#files+1]=stat
                    labels[#labels+1]=(stat.dir and "+ " or stat.link and "@ " or "  ")..name
                end
            end
        end
        selected=math.max(1,math.min(selected,#files))
    end
    local function cd(path)
        V.list(p,path)
        dir,offset,selected,filter=path,0,1,""
        refresh()
    end
    refresh()
    local function open()
        local file=files[selected]
        if not file then return end
        local path=V.resolve(p,file.path)
        if V.stat(p,path).dir then cd(path) return end
        local ext=path:lower():match("%.([%w]+)$") or ""
        local app=m.conf.assoc[ext] or ({png="viewer",bmp="viewer",ppm="viewer",nfp="viewer",dfpwm="media",
            pcm="media",wav="media",html="browser",txt="reader"})[ext] or "editor"
        m:open(app,path)
    end
    local function create(dirMode)
        w:ask(dirMode and "New directory" or "New file","",function(name)
            local path=resolve(name)
            assert(not V.exists(p,path),"Name in use")
            if dirMode then V.mkdir(p,path) else V.write(p,path,"") end
            refresh()
        end)
    end
    local function paste()
        local data=assert(m.clip.file,"Copy or cut a file first")
        local path=resolve(data.path:match("[^/]+$"))
        assert(not V.exists(p,path),"Destination exists")
        V.write(p,path,V.read(p,data.path))
        if data.cut then V.remove(p,data.path) m.clip.file=nil end
        refresh()
    end
    local function actions()
        local f=assert(files[selected],"Choose a file")
        w:menu(f.path,{"Open","Edit","Copy","Cut","Paste here","Rename","Properties","Permissions","Move to trash","Delete permanently"},function(i)
            if i==1 then open()
            elseif i==2 then m:open("editor",f.path)
            elseif i==3 or i==4 then
                assert(not f.dir and not f.link,"Select a regular file")
                m.clip.file={path=f.path,cut=i==4}
                m:notify(i==4 and "Cut" or "Copied")
            elseif i==5 then paste()
            elseif i==6 then
                w:ask("Rename",f.path:match("[^/]+$"),function(name)
                    assert(not f.dir and not f.link,"Regular files only")
                    local dst=resolve(name)
                    assert(not V.exists(p,dst),"Destination exists")
                    V.write(p,dst,V.read(p,f.path)) V.remove(p,f.path) refresh()
                end)
            elseif i==7 then m:notify(f.mode.." uid "..f.uid.." / "..f.size.." bytes")
            elseif i==8 then w:ask("Mode",f.mode,function(mode) V.set(p,f.path,mode) refresh() end)
            elseif i==9 then
                assert(not f.dir and not f.link,"Regular files only")
                local trash=p.u.home.."/.Trash"
                if not V.exists(p,trash) then V.mkdir(p,trash) end
                local dst=trash.."/"..f.path:match("[^/]+$")
                assert(not V.exists(p,dst),"Trash already contains this name")
                V.write(p,dst,V.read(p,f.path)) V.remove(p,f.path) refresh()
            else w:confirm("Delete "..f.path,function() V.remove(p,f.path,f.dir) refresh() end) end
        end)
    end
    local function tree()
        local dirs={"/"}
        local path=""
        for part in dir:gmatch("[^/]+") do path=path.."/"..part dirs[#dirs+1]=path end
        for _,f in ipairs(files) do if f.dir then dirs[#dirs+1]=f.path end end
        w:menu("Directory tree",dirs,function(i) cd(dirs[i]) end)
    end
    local function more()
        w:menu("Files",{"Actions","New file","New folder","Paste","Search","Switch view","Tree","Home","Trash","Refresh"},function(i)
            if i==1 then actions() elseif i==2 then create(false) elseif i==3 then create(true)
            elseif i==4 then paste()
            elseif i==5 then w:ask("Filter",filter,function(s) filter=s offset=0 refresh() end)
            elseif i==6 then view=3-view offset=0
            elseif i==7 then tree() elseif i==8 then cd(p.u.home)
            elseif i==9 then cd(p.u.home.."/.Trash") else refresh() end
        end)
    end
    local function draw(ui)
        ui:bar(1,{{"Up",function() cd(resolve("..")) end},{"Menu",more},{"Open",open},{"Tree",tree},{"Paste",paste}})
        ui:label(1,2,dir.."  "..filter,"9")
        if view==1 then
            offset=ui:list(1,3,ui.w,ui.h-3,labels,offset,selected,function(i,button,twice)
                selected=i
                if twice then open() end
            end)
        else
            local cols=math.max(2,math.floor(ui.w/11))
            local rows=math.max(1,math.floor((ui.h-3)/2))
            local rects=D.ext("dgtk").layout("grid",1,3,ui.w,rows*2,rows*cols,cols)
            offset=math.min(offset,math.max(0,#files-#rects))
            for k,r in ipairs(rects) do
                local i=k+offset
                if files[i] then
                    ui:icon(r[1],r[2],{files[i].dir and "[+]" or "[=]",labels[i]:sub(3,r[3]+1)},i==selected and "3" or "0")
                    ui:area(r[1],r[2],r[3],2,function(_,_,_,double) selected=i if double then open() end end)
                end
            end
        end
        ui:label(1,ui.h,#files.." items | Space: actions","8")
    end
    return {draw=draw,event=function(e,k)
        if e=="mouse_scroll" then offset=math.max(0,offset+k)
        elseif e=="key" then
            if k==keys.enter then open()
            elseif k==keys.backspace then cd(resolve(".."))
            elseif k==keys.space then more()
            elseif k==keys.up or k==keys.down then
                selected=math.max(1,math.min(#files,selected+(k==keys.up and -1 or 1)))
                offset=math.max(0,selected-w.h+3)
            end
        end
    end}
end
