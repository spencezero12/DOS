local D=...
local U,V,K,c=D.tui,D.fs,D.process,D.cmd
local function editor(p,path)
    local lines=V.exists(p,path) and D.lines(V.read(p,path)) or {""}
    if #lines==0 then lines[1]="" end
    local x,y,modified,offset=1,1,false,0
    U.frame(function()
        while true do
            local w,h=term.getSize()
            x=math.min(x,#lines[y]+1)
            offset=math.max(0,math.min(offset,y-1))
            if y>offset+h-2 then offset=y-h+2 end
            local left=math.max(0,x-w+2)
            local rows={}
            for i=offset+1,math.min(#lines,offset+h-2) do rows[i]=lines[i]:sub(left+1) end
            U.panel((modified and "* " or "")..path,rows,offset,nil,"F2 save  F3 exit  "..y..":"..x)
            term.setCursorPos(x-left,y-offset+1)
            term.setCursorBlink(true)
            local e,k=os.pullEvent()
            term.setCursorBlink(false)
            local before,after=lines[y]:sub(1,x-1),lines[y]:sub(x)
            if e=="char" or e=="paste" then
                k=k:gsub("[\r\n]"," ")
                lines[y],x,modified=before..k..after,x+#k,true
            elseif e=="key" then
                if k==keys.left then x=math.max(1,x-1)
                elseif k==keys.right then x=x+1
                elseif k==keys.up then y=math.max(1,y-1)
                elseif k==keys.down then y=math.min(#lines,y+1)
                elseif k==keys.home then x=1
                elseif k==keys["end"] then x=#lines[y]+1
                elseif k==keys.enter then
                    lines[y]=before
                    table.insert(lines,y+1,after)
                    x,y,modified=1,y+1,true
                elseif k==keys.backspace then
                    if x>1 then lines[y],x,modified=before:sub(1,-2)..after,x-1,true
                    elseif y>1 then
                        x=#lines[y-1]+1
                        lines[y-1]=lines[y-1]..table.remove(lines,y)
                        y,modified=y-1,true
                    end
                elseif k==keys.f2 then V.write(p,path,table.concat(lines,"\n").."\n") modified=false
                elseif k==keys.f3 and (not modified or U.input("Discard? [y/N]")=="y") then break end
            end
        end
    end)
end
c("nano","FILE","Edit text. F2 saves. F3 exits.",function(p,a) editor(p,a[1]) end,1,1,true)
c("crontab","","Edit root tasks as PERIOD_MINUTES DSH_COMMAND.",function(p)
    D.rootOnly(p) editor(p,"/etc/crontab")
end,0,0,true)
c("fm","[DIR]","Browse directories and read files. Q exits.",function(p,a)
    local dir=V.resolve(p,a[1] or ".")
    while true do
        local entries=V.list(p,dir)
        table.insert(entries,1,"..")
        local i=U.menu(dir,entries)
        if not i then return end
        local m=V.stat(p,dir.."/"..entries[i])
        if m.dir then dir=m.path
        elseif m.path:lower():match("%.png$") then D.commands.image.fn(p,{m.path})
        else U.page(m.path,V.read(p,m.path)) end
    end
end,0,1,true)
c("top","","Live process table. Q exits.",function(p)
    U.frame(function()
        while true do
            U.panel("Tasks",D.lines(D.ps(K.tasks)),0,nil,"Q exit")
            local timer=K.timer(p,1)
            repeat
                local e,k=os.pullEvent()
                if e=="key" and k==keys.q then return end
            until e=="timer" and k==timer
        end
    end)
end,0,0,true)
c("dosconfig","","Choose language or accent.",function(p)
    local i=U.menu("DOS",{"English","Español","Cyan","Lime","Orange"})
    if i and i<=2 then
        D.rootOnly(p)
        D.language=i==1 and "en" or "es"
        p.env.LANG=D.language
        D.write("/etc/lang",D.language)
    elseif i then U.accent=({[3]=colors.cyan,[4]=colors.lime,[5]=colors.orange})[i] end
end,0,0,true)
c("sysinfo","","Show device, platform and disk information.",function()
    return D.devices.info()..D.commands.uname.fn()..D.commands.df.fn()
end,0,0)
c("logview","","Page through recent system messages.",function() U.page("Log",D.commands.dmesg.fn()) end,0,0,true)
c("calc","EXPRESSION","Evaluate quoted arithmetic using + - * / % ^ and parentheses.",function(_,a)
    local s=table.concat(a," ")
    assert(#s<=200 and s:match("^[%d%.%s()+*/%%^%-]+$") and not s:find("..",1,true),"Invalid arithmetic")
    local f=assert(load("return "..s,"calc","t",{}))
    local n=f()
    assert(type(n)=="number" and math.abs(n)<math.huge,"Invalid result")
    return tostring(n).."\n"
end,1)
c("calendar","[YEAR MONTH]","Print Gregorian month. Defaults to current UTC.",function(_,a)
    local utc=os.date("!*t")
    local y,m=tonumber(a[1] or utc.year),tonumber(a[2] or utc.month)
    assert(#a~=1 and y and m and y%1==0 and m%1==0 and y>0 and y<10000 and m>0 and m<13,"Bad month")
    local leap=y%4==0 and (y%100~=0 or y%400==0)
    local days=({31,leap and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m]
    local z=y-(m<3 and 1 or 0)
    local first=(z+math.floor(z/4)-math.floor(z/100)+math.floor(z/400)+({0,3,2,5,0,3,5,1,4,6,2,4})[m]+1)%7
    local out=("%04d-%02d\nSu Mo Tu We Th Fr Sa\n"):format(y,m)..("   "):rep(first)
    for i=1,days do out=out..("%2d "):format(i)..((i+first)%7==0 and "\n" or "") end
    return out.."\n"
end,0,2)
local function environment(p,argv,stdin,buffer)
    local api={
        process={pid=p.pid,ppid=p.ppid,send=function(id,s) K.send(p,id,s) end},
        users={name=p.u.name,uid=p.u.uid,gid=p.u.gid},
        config={get=function(k) return p.env[k] end},
        fs={},events={sleep=function(n) K.sleep(p,n) end,
            receive=function() local _,id,s=os.pullEvent("ipc") return id,s end},
        term={size=term.getSize},net={get=function(url) return (D.net.request(url)) end},
        devices={list=function() return D.sorted(D.devices.items) end},
        services={status=function(n) return D.services.control(n,"status") end},
        packages={list=function() return D.packages.list() end},
        tui={},log=function(s) D.log(p.u.name.." "..tostring(s)) end}
    for _,name in ipairs({"read","write","list","stat","exists","mkdir","temp"}) do
        local fn=V[name]
        api.fs[name]=function(...) return fn(p,...) end
    end
    if D.extendSdk then D.extendSdk(p,api) end
    if K.focus==p.pid then api.tui.page=U.page api.tui.menu=U.menu end
    local function output(...)
        local words={}
        for i=1,select("#",...) do words[i]=tostring(select(i,...)) end
        buffer[#buffer+1]=table.concat(words,"\t").."\n"
    end
    return {dos=api,arg=argv,stdin=stdin,print=output,pairs=pairs,ipairs=ipairs,assert=assert,
        tonumber=tonumber,tostring=tostring,type=type,error=error,select=select,pcall=pcall,
        string=D.copy(string),table=D.copy(table),math=D.copy(math),bit32=D.copy(bit32)}
end
function D.sdk(p,s,argv,input)
    local output={}
    local f=assert(load(s,"DOS app","t",environment(p,argv,input,output)))
    local code=f()
    return table.concat(output),tonumber(code) or 0
end
c("lua","[FILE]","Run a DOS Lua file or open the expression REPL. Type exit to leave.",function(p,a,input)
    if a[1] then return D.sdk(p,V.read(p,a[1]),{},input) end
    local out={}
    local env=environment(p,{},"",out)
    while true do
        write("lua> ")
        local s=read()
        if s=="exit" then break end
        local f,why=load("return "..s,"repl","t",env)
        if not f then f,why=load(s,"repl","t",env) end
        if f then
            local ok,v=pcall(f)
            for _,line in ipairs(out) do write(line) end
            for i=#out,1,-1 do out[i]=nil end
            if not ok then printError(v) elseif v~=nil then print(v) end
        else printError(why) end
    end
end,0,1,true)
