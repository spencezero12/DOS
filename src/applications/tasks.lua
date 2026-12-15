local D=...
return function(w)
    local page=w.name
    local offset=0
    local function select(name) page=name offset=0 end
    local function signal()
        w:ask("PID to stop","",function(s)
            local id=tonumber(s)
            assert(id and id~=w.p.pid,"Invalid PID")
            w:confirm("End PID "..id,function() D.process.signal(w.p,id,"TERM") end)
        end)
    end
    local function draw(ui)
        ui:bar(1,{{"PS",function() select("tasks") end},{"Dev",function() select("devices") end},
            {"DPX",function() select("perf") end},{"Log",function() select("log") end},{"Kill",signal}})
        local data
        if page=="tasks" then data=D.ps(D.process.tasks)
        elseif page=="devices" then data=D.commands.peripherals.fn(w.p,{})
        elseif page=="log" then data=D.read("/var/log/syslog","")
        else
            local s=w.wm.output.stats
            data=("Compose %.1f/s\nPresent %.1f/s\nWith changes %.1f/s\nDFR target %d / %d\nChanged %d cells\n%d blits\nCompose %d ms\nConvert %d ms\nPresent %d ms\nInput to draw %d ms\n%s"):format(
                s.composed or 0,s.fps or 0,s.visible or 0,s.target or 0,w.wm.conf.fps,s.changed or 0,s.calls or 0,s.compose or 0,s.convert or 0,s.present or 0,s.input or 0,D.commands.df.fn())
        end
        offset=ui:list(1,2,ui.w,ui.h-1,D.lines(data),offset)
    end
    return {draw=draw,tick=function() offset=math.max(0,offset) end,
        event=function(e,k) if e=="mouse_scroll" then offset=offset+k end end}
end
