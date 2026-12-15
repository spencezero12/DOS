-- One dispatcher owns the host event stream. Foreground jobs own terminal input.
local D=...
local K={tasks={},timers={},next=0,mail={},focus=0}
D.process=K
local input={char=true,key=true,key_up=true,paste=true,mouse_click=true,mouse_up=true,
    mouse_drag=true,mouse_scroll=true,terminate=true,file_transfer=true}
local function enqueue(id,...)
    assert(#K.mail<256,"IPC queue full")
    K.mail[#K.mail+1]={id,table.pack(...)}
end
K.post=enqueue
function K.spawn(parent,name,fn,focus)
    assert(#D.sorted(K.tasks)<64,"Process limit")
    K.next=K.next+1
    local p={pid=K.next,ppid=parent.pid or 0,u=parent.u,name=name,state="READY",
        env=D.copy(parent.env),cwd=parent.cwd,ticks=0,priority=0,input="",output="",err=""}
    p.co=coroutine.create(function() return fn(p) end)
    K.tasks[p.pid]=p
    if focus then K.focus=p.pid end
    enqueue(p.pid,"start")
    return p
end
function K.timer(p,n)
    local t=os.startTimer(n)
    K.timers[t]=p.pid
    return t
end
function K.sleep(p,n)
    local timer=K.timer(p,n)
    repeat local _,t=os.pullEvent("timer") until t==timer
end
function K.send(p,id,data)
    local dst=assert(K.tasks[id],"No such process")
    assert(p.u.uid==0 or p.u.uid==dst.u.uid,"Permission denied")
    assert(type(data)=="string" and #data<=4096,"Invalid IPC data")
    enqueue(id,"ipc",p.pid,data)
end
local function finish(p,code)
    if D.net then
        for url,owner in pairs(D.net.active) do
            if owner==p.pid then D.net.active[url]=nil end
        end
    end
    if D.packages and D.packages.busy==p.pid then D.packages.busy=false end
    if p.temporary then D.fs.cleanup(p) end
    p.state,p.code="TERMINATED",code
    K.tasks[p.pid]=nil
    if K.focus==p.pid then K.focus=p.ppid end
    for id,owner in pairs(K.timers) do
        if owner==p.pid then os.cancelTimer(id) K.timers[id]=nil end
    end
    if K.tasks[p.ppid] then enqueue(p.ppid,"exit",p.pid,code) end
end
function K.signal(p,id,sig)
    local t=assert(K.tasks[id],"No such process")
    assert(p.u.uid==0 or p.u.uid==t.u.uid,"Permission denied")
    assert(not t.system and p~=t,"Protected process")
    if sig=="STOP" then t.state="STOPPED"
    elseif sig=="CONT" then
        if t.state=="STOPPED" then
            t.state=t.filter and "WAITING" or "READY"
            if t.pending then enqueue(id,table.unpack(t.pending,1,t.pending.n)) t.pending=nil end
        end
    elseif sig=="TERM" then finish(t,143)
    else error("Expected STOP, CONT or TERM") end
end
local function step(p,e,private)
    local name=e[1]
    if not private and input[name] and p.pid~=K.focus then return end
    if p.filter and p.filter~=name and name~="terminate" then return end
    if p.state=="STOPPED" then
        if private then p.pending=e end
        return
    end
    if p.state=="READY" and name~="start" then return end
    p.state="RUNNING"
    p.ticks=p.ticks+1
    K.current=p
    local ok,v=coroutine.resume(p.co,table.unpack(e,1,e.n))
    K.current=nil
    if not ok or coroutine.status(p.co)=="dead" then
        if not ok then D.log("Task failure "..p.name) end
        finish(p,ok and (tonumber(v) or 0) or 1)
    else p.state,p.filter="WAITING",v end
end
function K.dispatch(...)
    local e=table.pack(...)
    if (e[1]=="http_success" or e[1]=="http_failure") and D.net then
        local owner=D.net.active[e[2]]
        if K.tasks[owner] then step(K.tasks[owner],e,true) return end
    end
    if e[1]=="timer" and K.timers[e[2]] then
        local pid=K.timers[e[2]]
        K.timers[e[2]]=nil
        if K.tasks[pid] then step(K.tasks[pid],e,true) end
        return
    end
    local ids=D.sorted(K.tasks)
    table.sort(ids,function(a,b)
        local x,y=K.tasks[a],K.tasks[b]
        if x.priority==y.priority then return a<b end
        return x.priority<y.priority
    end)
    local focus=K.focus
    for _,id in ipairs(ids) do
        if K.tasks[id] and (not input[e[1]] or id==focus) then step(K.tasks[id],e,false) end
    end
end
function K.drain()
    local n=0
    while #K.mail>0 and n<64 do
        local pair=table.remove(K.mail,1)
        local p=K.tasks[pair[1]]
        if p then step(p,pair[2],true) end
        n=n+1
    end
    if #K.mail>0 then os.queueEvent("dos_tick") end
end
function K.run()
    while not D.exit and next(K.tasks) do
        K.drain()
        if not D.exit and next(K.tasks) then K.dispatch(os.pullEventRaw()) end
    end
end
function D.pause()
    if K.current then K.sleep(K.current,0) else sleep(0) end
end
