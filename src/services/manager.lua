local D=...
local K=D.process
local S={units={},enabled=D.load("/etc/rc.d/enabled", {syslogd=true,devd=true,netd=true,crond=true,login=true})}
D.services=S
local function define(name,needs,run)
    S.units[name]={name=name,needs=needs,run=run,failures=0}
end
define("syslogd",{},function(p)
    while true do K.sleep(p,10) D.flush() end
end)
define("devd",{"syslogd"},function()
    D.devices.scan()
    while true do
        local e=os.pullEvent()
        if e=="peripheral" or e=="peripheral_detach" then D.devices.scan() end
    end
end)
define("netd",{"devd"},function()
    local side=D.read("/etc/modem","")
    if side~="" and peripheral.getType(side)=="modem" then D.peer.open(side) end
    while true do
        local e,id,msg,proto=os.pullEvent()
        if e=="rednet_message" then D.peer.accept(id,msg,proto)
        elseif e=="peripheral_detach" and id==D.peer.side then D.peer.close()
        elseif e=="peripheral" and id==D.read("/etc/modem","") then D.peer.open(id) end
    end
end)
define("crond",{"syslogd"},function(p)
    local minute=0
    while true do
        K.sleep(p,60)
        minute=minute+1
        for _,line in ipairs(D.lines(D.read("/etc/crontab",""))) do
            local period,body=line:match("^(%d+)%s+(.+)$")
            if period and tonumber(period)>0 and minute%tonumber(period)==0 then
                local task=body
                K.spawn(p,"cron",function(t)
                    D.users.session(t,D.root)
                    local _,rc=D.exec(t,task)
                    D.log("cron exit "..rc)
                    return rc
                end)
            end
        end
    end
end)
define("login",{"syslogd"},function(p) D.login(p) end)
local function alive(unit) return unit.proc and K.tasks[unit.proc.pid] end
function S.start(name,seen)
    local unit=assert(S.units[name],"No such service")
    if alive(unit) then return end
    seen=seen or {}
    assert(not seen[name],"Service dependency cycle")
    seen[name]=true
    for _,dep in ipairs(unit.needs) do S.start(dep,seen) end
    seen[name]=nil
    unit.wanted=true
    unit.proc=K.spawn(S.init,name,unit.run,name=="login")
    unit.proc.system=true
    D.log("Started "..name)
end
function S.control(name,op)
    local unit=assert(S.units[name],"Unknown service")
    if op=="status" then
        return name.." "..(alive(unit) and unit.proc.state or "DOWN")..(S.enabled[name] and " enabled" or " disabled").."\n"
    end
    assert(name~="login","Login is required. Use logout or craftos.")
    if op=="enable" or op=="disable" then
        S.enabled[name]=op=="enable"
        D.save("/etc/rc.d/enabled",S.enabled)
        return
    end
    if op=="stop" or op=="restart" then
        for _,u in pairs(S.units) do
            for _,dep in ipairs(u.needs) do assert(dep~=name or not alive(u),u.name.." depends on "..name) end
        end
        unit.wanted=false
        if alive(unit) then
            unit.proc.system=false
            K.signal(S.init,unit.proc.pid,"TERM")
        end
        if name=="netd" then D.peer.close() end
        D.log("Stopped "..name)
    end
    if op=="start" or op=="restart" then unit.failures=0 S.start(name)
    else assert(op=="stop","Invalid action") end
end
function S.supervise(p)
    S.init=p
    if D.mode~="single" then
        for _,name in ipairs(D.sorted(S.units)) do
            if S.enabled[name] and name~="login" then S.start(name) end
        end
    end
    S.start("login")
    while not D.exit do
        K.sleep(p,3)
        for name,unit in pairs(S.units) do
            if unit.wanted and not alive(unit) then
                unit.failures=unit.failures+1
                if unit.failures<=3 then S.start(name)
                else
                    unit.wanted=false
                    D.log("Restart limit "..name)
                    if name=="login" then printError("Login unavailable. CraftOS recovery.") D.exit="craftos" end
                end
            end
        end
    end
end
