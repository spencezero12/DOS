local D=...
return function(w)
    local m,p=w.wm,w.p
    local c=m.conf
    local rows,offset={},0
    local function apply(repaint)
        if repaint then m:background() end
        m:save()
        for _,win in ipairs(m.windows) do win:refresh() end
    end
    local function row(name,fn,key) rows[#rows+1]={name,fn,key} end
    local function pick(name,key,choices,repaint)
        row(name,function()
            local labels={}
            for _,v in ipairs(choices) do labels[#labels+1]=tostring(v) end
            w:menu(name,labels,function(i)
                c[key]=choices[i]
                if key=="profile" then D.setProfile(c,c.profile)
                elseif key=="fps" or key=="filter" or key=="mode" or key=="dither" then c.profile="Custom" end
                apply(repaint)
            end)
        end,key)
    end
    local function toggle(name,key)
        row(name,function() c[key]=not c[key] if key=="rotate" then c.profile="Custom" end apply(false) end,key)
    end
    pick("Profile","profile",{"Performance","Balanced","Quality","Custom"},true)
    pick("Theme","theme",{"night","dark","light","classic","mono"},true)
    row("Theme editor",function()
        local names={"Text","Accent","Window","Panel","Background","Reset custom colors"}
        local slots={1,4,14,15,16}
        w:menu("Customize palette",names,function(i)
            if i==#names then c.palette={} apply(true) return end
            local slot=slots[i]
            local themes=D.ext("dde-themes")
            local color=c.palette[slot] or (themes[c.theme] or themes.night)[slot]
            w:ask(names[i].." #RRGGBB",("#%06X"):format(color),function(s)
                assert(s:match("^#%x%x%x%x%x%x$"),"Invalid RGB")
                c.palette[slot]=tonumber(s:sub(2),16)
                apply(true)
            end)
        end)
    end)
    row("Wallpaper",function()
        local options={"dusk","tide","plum","Solid color","Local image","Download image"}
        local function change(name)
            local old=c.walls[m.space]
            c.walls[m.space]=name
            local ok,why=pcall(function() m:background() end)
            if not ok then c.walls[m.space]=old error(why) end
            apply(false)
        end
        w:menu("Workspace "..m.space,options,function(i)
            if i<4 then change(options[i])
            elseif i==4 then w:ask("#RRGGBB","#191820",function(s) assert(s:match("^#%x%x%x%x%x%x$"),"Invalid RGB") change(s) end)
            elseif i==5 then w:picker(".",function(path) m:open("viewer",path) end)
            else w:ask("Direct image URL","https://",function(url)
                w:ask("New file","wall.png",function(path) D.net.download(p,url,path) m:open("viewer",D.fs.resolve(p,path)) end)
            end) end
        end)
    end)
    pick("Wallpaper fit","fit",{"fit","fill","stretch","center","tile"},true)
    toggle("Rotate every minute","rotate")
    toggle("Desktop icons","icons")
    toggle("Top panel","panel")
    pick("DPX virtual","mode",{"native","low","standard","high","extended","ultra"},true)
    pick("Filter","filter",{"nearest","bilinear","area"},true)
    pick("Dithering","dither",{"none","ordered","floyd"},true)
    pick("FPS cap","fps",{10,15,20,30,60})
    row("Screen on next login",function()
        local screens={"Local"}
        for name,v in pairs(D.devices.scan()) do if v.type=="monitor" then screens[#screens+1]=name end end
        w:menu("Display",screens,function(i) c.monitor=i==1 and "" or screens[i] apply(false) end)
    end)
    pick("Double click ms","double",{200,300,400,600,850})
    pick("Menu shortcut","menuKey",{"f1","insert","home"})
    pick("Terminal shortcut","terminalKey",{"f2","pageUp","pageDown"})
    toggle("Auto start","autostart")
    toggle("Restore windows","restore")
    toggle("Notification sounds","sound")
    row("Audio",function() m:open("mixer") end)
    local function network()
        w:menu("Network",{"Status","Enable HTTP","Disable HTTP","Open modem","Close modem"},function(i)
            if i==1 then m:notify(D.commands.ip.fn()) return end
            w:admin(function(root)
                if i==4 then w:ask("Modem name","left",function(s) D.commands.netctl.fn(root,{"open",s}) end)
                else D.commands.netctl.fn(root,{i==2 and "on" or i==3 and "off" or "close"}) end
            end)
        end)
    end
    row("Network",network)
    local function users()
        local names=D.sorted(D.users.users)
        table.insert(names,"+ Add user")
        w:menu("Accounts",names,function(i)
            local name=names[i]
            w:admin(function()
                local function password(user,add)
                    w:ask("New local password","",function(s)
                        w:ask("Repeat password","",function(again)
                            assert(again==s,"Passwords differ")
                            if add then D.users.add(user,s) else D.users.change(user,s) end
                            m:notify("Updated "..user)
                        end,true)
                    end,true)
                end
                if i==#names then w:ask("Username","",function(user) password(user,true) end)
                else
                    w:menu(name,{"Change password","Allow sudo","Remove sudo"},function(j)
                        if j==1 then password(name) else D.users.manage("usermod",name,j==2 and "+sudo" or "-sudo") end
                    end)
                end
            end)
        end)
    end
    row("Accounts",users)
    row("File associations",function()
        w:ask("Extension","txt",function(ext)
            assert(ext:match("^%w+$"),"Invalid extension")
            local opts={"editor","reader","viewer","media","browser"}
            w:menu("Open with",opts,function(i) c.assoc[ext]=opts[i] apply(false) end)
        end)
    end)
    row("Clear clipboard",function() m.clip.text,m.clip.file=nil,nil m:notify("Clipboard cleared") end)
    row("Clear saved bookmarks",function()
        local path=p.u.home.."/.bookmarks"
        if D.fs.exists(p,path) then w:confirm("Delete bookmarks?",function() D.fs.remove(p,path) end) end
    end)
    row("System updates",function()
        local text=D.commands["dos-update"].fn(p,{"check"})
        w:menu("F12 then sudo dos-update",D.lines(text),function() m:notify("Run sudo dos-update from DSH") end)
    end)
    row("Power / exit",function() m:power() end)
    row("System info",function() m:notify(D.commands.sysinfo.fn()) end)
    row("Reset settings",function()
        w:confirm("Reset desktop?",function() c=D.preferences(p,true) m.conf=c apply(true) end)
    end)
    if w.name=="users" then users() elseif w.name=="network" then network() end
    local selected=1
    local function draw(ui)
        local labels={}
        for i,r in ipairs(rows) do labels[i]=r[1]..(r[3] and "  "..tostring(c[r[3]]) or "") end
        offset=ui:list(1,1,ui.w,ui.h,labels,offset,selected,function(i) selected=i rows[i][2]() end)
    end
    return {draw=draw,event=function(e,k)
        if e=="mouse_scroll" then offset=offset+k
        elseif e=="key" then
            if k==keys.enter then rows[selected][2]() return end
            selected=math.max(1,math.min(#rows,selected+(k==keys.up and -1 or k==keys.down and 1 or 0)))
            offset=math.max(0,selected-w.h)
        end
    end}
end
