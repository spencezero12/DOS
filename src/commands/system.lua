local D=...
local K,V,U,c=D.process,D.fs,D.users,D.cmd
function D.rootOnly(p) assert(p.u.uid==0,"Root required") end
c("uname version","","Print DOS and CraftOS versions.",function() return "DOS "..D.version.." / "..os.version().."\n" end,0,0)
c("hostname","[NAME]","Read or persist the system name.",function(p,a)
    if a[1] then
        D.rootOnly(p)
        assert(a[1]:match("^[%w_-]+$") and #a[1]<=32,"Invalid hostname")
        D.write("/etc/hostname",a[1])
        D.hostname,p.env.HOSTNAME=a[1],a[1]
    end
    return D.hostname.."\n"
end,0,1)
c("uptime","","Seconds since the computer started.",function() return ("%.2f s\n"):format(os.clock()) end,0,0)
c("date","","Show UTC time.",function() return os.date("!%Y-%m-%d %H:%M:%S UTC").."\n" end,0,0)
c("id whoami who users","","Show identity or console session.",function(p,_,s,name)
    if name=="id" then return ("uid=%d(%s) gid=%d\n"):format(p.u.uid,p.u.name,p.u.gid) end
    if name=="whoami" then return p.u.name.."\n" end
    local login=D.services.units.login.proc
    return login and login.u.name.."\n" or ""
end,0,0)
c("env export","[KEY=value]","Display variables or set one with export.",function(p,a,_,name)
    if name=="export" then
        local key,v=(a[1] or ""):match("^([%a_][%w_]*)=(.*)$")
        assert(key,"Expected KEY=value")
        p.env[key]=v
    else
        assert(#a==0,"Use env")
        local out={}
        for _,k in ipairs(D.sorted(p.env)) do out[#out+1]=k.."="..p.env[k] end
        return table.concat(out,"\n").."\n"
    end
end,0,1)
function D.ps(tasks)
    local lines={"PID PPID UID STATE    TICKS NAME"}
    for _,id in ipairs(D.sorted(tasks)) do
        local t=tasks[id]
        lines[#lines+1]=("%3d %4d %3d %-8s %d %s"):format(id,t.ppid,t.u.uid,t.state,t.ticks,t.name)
    end
    return table.concat(lines,"\n").."\n"
end
c("jobs ps","","Show session jobs or all processes.",function(p,_,s,name) return D.ps(name=="jobs" and p.jobs or K.tasks) end,0,0)
c("kill","PID [STOP|CONT|TERM]","Send a logical signal. Default TERM.",function(p,a) K.signal(p,tonumber(a[1]),a[2] or "TERM") end,1,2)
c("nice","PID ORDER","Set event dispatch order (0 through 19). Lower runs first.",function(p,a)
    local t=assert(K.tasks[tonumber(a[1])],"Unknown PID")
    local n=tonumber(a[2])
    assert(t.u.uid==p.u.uid or p.u.uid==0,"Permission denied")
    assert(n and n>=0 and n<=19 and n%1==0,"Invalid order")
    t.priority=n
end,2,2)
c("fg bg","[PID]","Resume a job. fg waits and collects output.",function(p,a,_,name)
    local ids=D.sorted(p.jobs)
    local id=a[1] and tonumber(a[1]) or ids[#ids]
    local job=assert(p.jobs[id],"Unknown job")
    if job.state=="STOPPED" then K.signal(p,id,"CONT") end
    if name=="fg" then
        if K.tasks[id] then K.focus=id end
        while K.tasks[id] do os.pullEvent("exit") end
        K.focus=p.pid
        p.jobs[id]=nil
        return job.output,job.code
    end
end,0,1,true)
c("sleep","SECONDS","Suspend the current task.",function(p,a)
    local s=tonumber(a[1])
    assert(s and s>=0 and s<=86400,"Invalid delay")
    K.sleep(p,s)
end,1,1)
c("clear","","Clear terminal.",function() term.clear() term.setCursorPos(1,1) end,0,0,true)
c("history","","Show recent DSH commands.",function(p) return table.concat(p.history,"\n").."\n" end,0,0)
c("reboot shutdown craftos dos-uninstall","","Request controlled root exit.",function(p,a,s,name)
    D.rootOnly(p)
    D.exit=name=="dos-uninstall" and "uninstall" or name
end,0,0,true)
c("service","NAME ACTION","Use start, stop, restart, status, enable or disable.",function(p,a)
    if a[2]~="status" then D.rootOnly(p) end
    return D.services.control(a[1],a[2])
end,2,2)
c("dmesg","","Read recent system log.",function() D.flush() return D.read("/var/log/syslog","") end,0,0)
c("useradd","NAME","Create a local account and home.",function(p,a)
    D.rootOnly(p) U.add(a[1],U.newpass())
end,1,1,true)
c("userdel groupadd groupdel","NAME","Remove a user without deleting home or manage a group.",function(p,a,_,cmd)
    D.rootOnly(p) U.manage(cmd,a[1])
end,1,1)
c("usermod","NAME GROUP|+sudo|-sudo","Change primary group or sudo permission.",function(p,a)
    D.rootOnly(p) U.manage("usermod",a[1],a[2])
end,2,2)
c("passwd","[NAME]","Set a new local password.",function(p,a)
    local user=a[1] or p.u.name
    if p.u.uid~=0 then assert(user==p.u.name and U.verify(user,U.secret()),"Denied") end
    U.change(user,U.newpass())
end,0,1,true)
c("sudo","COMMAND [args]","Run one command as root after authenticating.",function(p,a,s)
    if p.u.uid~=0 then assert(U.sudo[p.u.name] and U.verify(p.u.name,U.secret()),"Denied") end
    local t=D.copy(p)
    t.u,t.env,t.alias,t.functions,t.jobs=D.root,D.copy(p.env),{},{},{}
    t.env.USER,t.env.HOME,t.env.PATH="root","/root","/bin:/usr/bin"
    assert(a[1]~="sudo","Nested sudo")
    return D.invoke(t,a,s)
end,1,nil,true)
c("su","[USER]","Enter a nested login shell. logout returns.",function(p,a)
    local user=a[1] or "root"
    assert((p.level or 0)<4 and U.users[user] and (p.u.uid==0 or U.verify(user,U.secret())),"Denied")
    local t=D.copy(p)
    t.level=(p.level or 0)+1
    U.session(t,U.users[user])
    D.shell(t)
    for id in pairs(t.jobs) do if K.tasks[id] then K.signal(D.admin,id,"TERM") end end
end,0,1,true)
c("login logout","","End the current console session.",function(p) p.logout=true end,0,0,true)
c("which whereis","NAME","Resolve DSH command path.",function(p,a)
    return assert(D.locate(p,a[1]),"No such command").."\n"
end,1,1)
c("help man apropos","[COMMAND]","List commands, open one entry or search descriptions.",function(p,a,_,name)
    local names=D.sorted(D.commands)
    if name=="apropos" then
        local found={}
        for _,k in ipairs(names) do
            if (k.." "..D.commands[k].info):lower():find(assert(a[1],"Missing query"):lower(),1,true) then found[#found+1]=k end
        end
        return table.concat(found," ").."\n"
    end
    if not a[1] then
        return (p.env.LANG=="es" and "Comandos de DOS. Usa man COMANDO.\n" or "DOS commands. Try man NAME.\n")..table.concat(names," ").."\n"
    end
    local cmd=assert(D.commands[a[1]],"No manual entry")
    return cmd.usage.."\n"..cmd.info.."\n"
end,0,1)
