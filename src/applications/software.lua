local D=...
local A=D.packages
return function(w)
    local p=w.p
    local items,names,filter,offset,installed={},{},"",0,false
    local function refresh()
        items,names={},{}
        local index=installed and A.list() or A.index()
        for _,name in ipairs(D.sorted(index)) do
            local r=index[name]
            if (name.." "..r.Description):lower():find(filter:lower(),1,true) then
                items[#items+1]=(D.has(name) and "* " or "  ")..name.." "..r.Version
                names[#names+1]=name
            end
        end
    end
    local function manage(cmd,args)
        w:admin(function(root)
            local result=D.commands[cmd].fn(root,args)
            w.wm:notify(result or "Transaction complete")
            refresh()
        end)
    end
    local function inspect(i)
        local name=names[i]
        local r=(installed and A.list() or A.index())[name]
        local ops={"Description","Dependencies","Install","Reinstall","Remove","Purge"}
        w:menu(name,ops,function(index)
            if index==1 then w:menu(name,D.tui.wrap(r.Description,w.w-1),function() refresh() end)
            elseif index==2 then
                local list=#r.Depends>0 and r.Depends or {"No dependencies"}
                w:menu("Dependencies",list,function() refresh() end)
            else
                local action=ops[index]:lower()
                w:confirm(action.." "..name,function() manage("apt",{action,name}) end)
            end
        end)
    end
    local function options()
        w:menu("Software",{"All packages","Installed","Refresh catalogs","Upgrade packages","Install .dospkg","Sources","Channel","Log"},function(i)
            if i<=2 then installed=i==2 refresh()
            elseif i==3 then manage("apt",{"update"})
            elseif i==4 then w:confirm("Upgrade packages?",function() manage("apt",{"upgrade"}) end)
            elseif i==5 then w:picker(".",function(path) w:confirm("Trust local package?",function() manage("dpkg",{"-i",path}) end) end)
            elseif i==6 then w.wm:open("reader","/etc/apt/sources.list")
            elseif i==7 then
                local choices={"stable","testing","unstable"}
                w:menu("Built-in catalog",choices,function(n)
                    local channel=choices[n]
                    w:confirm("Replace primary source?",function()
                        w:admin(function(root)
                            local base="/etc/apt/"
                            local prev,src=D.read(base.."channel"),D.read(base.."sources.list")
                            local ok,why=pcall(function()
                                D.write(base.."channel",channel)
                                D.write(base.."sources.list",channel.." builtin\n")
                                D.commands.apt.fn(root,{"update"})
                            end)
                            if not ok then D.write(base.."channel",prev) D.write(base.."sources.list",src) error(why) end
                            refresh()
                        end)
                    end)
                end)
            else w.wm:open("reader","/var/log/apt/history") end
        end)
    end
    refresh()
    return {draw=function(ui)
        ui:bar(1,{{"Menu",options},{"Search",function() w:ask("Search",filter,function(s) filter=s refresh() end) end},
            {"Sync",function() manage("apt",{"update"}) end}})
        offset=ui:list(1,2,ui.w,ui.h-2,items,offset,nil,inspect)
        ui:label(1,ui.h,#names.." packages | * installed","9")
    end,event=function(e,k) if e=="mouse_scroll" then offset=offset+k end end}
end
