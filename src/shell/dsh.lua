local D=...
local V,K=D.fs,D.process
D.commands={}
function D.cmd(names,usage,info,fn,min,max,interactive)
    for name in names:gmatch("%S+") do
        assert(not D.commands[name],"Duplicate command "..name)
        D.commands[name]={usage=name.." "..usage,info=info,fn=fn,min=min or 0,max=max,interactive=interactive}
    end
end
local operators={["|"]=true,["&"]=true,[">"]=true,["<"]=true,[";"]=true,
    ["&&"]=true,["||"]=true,[">>"]=true}
local function lex(s)
    local list,word,quote,i={},nil,nil,1
    local function endword()
        if word then list[#list+1]=word word=nil end
    end
    while i<=#s do
        local c=s:sub(i,i)
        if not quote and c:match("%s") then endword()
        elseif not quote and c=="#" and not word then break
        elseif not quote and operators[c] then
            endword()
            if operators[s:sub(i,i+1)] then c=s:sub(i,i+1) i=i+1 end
            list[#list+1]={op=c}
        else
            word=word or {}
            if c==quote then quote=nil
            elseif not quote and (c=="'" or c=='"') then quote=c
            elseif c=="\\" and quote~="'" then
                i=i+1
                assert(i<=#s,"Trailing escape")
                word[#word+1]={s:sub(i,i)}
            elseif c=="$" and quote~="'" then
                local key=s:sub(i+1):match("^([%a_][%w_]*)") or s:sub(i+1):match("^([%d?])")
                if key then i=i+#key word[#word+1]={key,var=true}
                else word[#word+1]={c} end
            else
                if not quote and (c=="*" or c=="?") then word.glob=true end
                word[#word+1]={c}
            end
        end
        i=i+1
    end
    assert(not quote,"Unclosed quote")
    endword()
    return list
end
local function parse(s)
    local tokens,groups=lex(s),{}
    local cmd,pipe,gate={},{},";"
    local function finish(op)
        assert(#cmd>0,"Missing command")
        pipe[#pipe+1]=cmd
        cmd={}
        if op~="|" then
            groups[#groups+1]={gate=gate,pipe=pipe,bg=op=="&"}
            gate,pipe=op,{}
        end
    end
    local i=1
    while i<=#tokens do
        local t=tokens[i]
        if not t.op then cmd[#cmd+1]=t
        elseif t.op=="<" or t.op==">" or t.op==">>" then
            i=i+1
            assert(tokens[i] and not tokens[i].op,"Missing redirect path")
            if t.op=="<" then cmd.input=tokens[i]
            else cmd.output=tokens[i] cmd.append=t.op==">>" end
        else finish(t.op) end
        i=i+1
    end
    if next(cmd) or #pipe>0 or gate=="&&" or gate=="||" then finish(";") end
    return groups
end
local function expand(p,word)
    local out={}
    for i,chunk in ipairs(word) do
        local key=chunk[1]
        out[i]=chunk.var and (p.env[key] or "") or key
    end
    return table.concat(out)
end
local function args(p,cmd)
    local a={}
    for _,word in ipairs(cmd) do
        local s=expand(p,word)
        local n=#a
        if word.glob then
            local dir,mask=s:match("^(.-)([^/]*)$")
            local pattern="^"..mask:gsub("([%^%$%(%)%%%.%[%]%+%-])","%%%1"):gsub("%*",".*"):gsub("%?",".").."$"
            for _,name in ipairs(V.list(p,dir=="" and "." or dir)) do
                if name:match(pattern) and (mask:sub(1,1)=="." or name:sub(1,1)~=".") then a[#a+1]=dir..name end
            end
        end
        if #a==n then a[n+1]=s end
    end
    return a
end
function D.locate(p,name)
    if D.commands[name] then return "/bin/"..name end
    if name:find("/") then
        if V.exists(p,name) then return V.resolve(p,name) end
    else
        for dir in p.env.PATH:gmatch("[^:]+") do
            if V.exists(p,dir.."/"..name) then return dir.."/"..name end
        end
    end
end
local function script(p,s,a)
    local old=p.env
    p.env=D.copy(old)
    for i=1,9 do p.env[tostring(i)]=a[i] or "" end
    local body={}
    for _,line in ipairs(D.lines(s:gsub("\r",""))) do
        if line:find("%S") and not line:match("^%s*#") then
            body[#body+1]=line:gsub("%s+#.*$",""):gsub(";%s*$","")
        end
    end
    local ok,out,code=pcall(D.exec,p,table.concat(body,";"))
    p.env=old
    assert(ok,out)
    return out,code
end
function D.invoke(p,a,input)
    local name=table.remove(a,1)
    local cmd=D.commands[name] or D.commands[name:match("^/bin/([^/]+)$")]
    if cmd then name=name:gsub("^/bin/","") end
    if p.alias[name] then
        local alias={}
        for v in p.alias[name]:gmatch("%S+") do alias[#alias+1]=v end
        for _,v in ipairs(a) do alias[#alias+1]=v end
        a=alias
        name=assert(table.remove(a,1),"Empty alias")
        cmd=D.commands[name]
    end
    if p.functions[name] then return script(p,p.functions[name],a) end
    if cmd then
        if a[1]=="--help" then return cmd.usage.."\n"..cmd.info.."\n" end
        assert(#a>=cmd.min and (not cmd.max or #a<=cmd.max),"Usage: "..cmd.usage)
        if cmd.interactive and not (name=="lua" and a[1]) then
            if p.pid~=K.focus and D.desktop then return "Use F12 to return to DSH, then run "..name.." there.\n",1 end
            assert(p.pid==K.focus,"Foreground required")
        end
        return cmd.fn(p,a,input,name)
    end
    local path=assert(D.locate(p,name),name..": command not found")
    V.access(p,path,1)
    local s=V.read(p,path)
    if s:match("^#!dos%-lua\n") then return D.sdk(p,s:match("^[^\n]*\n(.*)"),a,input) end
    return script(p,s:gsub("^#![^\n]*\n",""),a)
end
local function pipeline(p,pipe)
    local data,code="",0
    for _,cmd in ipairs(pipe) do
        if cmd.input then data=V.read(p,expand(p,cmd.input)) end
        local out,rc=D.invoke(p,args(p,cmd),data)
        data,code=out or "",rc or 0
        assert(type(data)=="string" and #data<=524288,"Pipeline exceeds limit")
        if cmd.output then V.write(p,expand(p,cmd.output),data,cmd.append) data="" end
    end
    return data,code
end
local function execute(p,s)
    local result,code={},0
    for _,group in ipairs(parse(s)) do
        if (group.gate~="&&" or code==0) and (group.gate~="||" or code~=0) then
            if group.bg then
                local job=K.spawn(p,expand(p,group.pipe[1][1]),function(t)
                    t.alias,t.functions,t.jobs,t.history=D.copy(p.alias),D.copy(p.functions),{},{}
                    local ok,out,rc=pcall(pipeline,t,group.pipe)
                    t.output=tostring(out or "")
                    return ok and rc or 1
                end)
                p.jobs[job.pid]=job
                result[#result+1]="["..job.pid.."] "..job.name.."\n"
                code=0
            else
                local ok,out,rc=pcall(pipeline,p,group.pipe)
                if not ok and tostring(out)=="Terminated" then error("Terminated",0) end
                code=ok and rc or 1
                result[#result+1]=ok and out or ("dsh: "..tostring(out).."\n")
            end
            p.env["?"]=tostring(code)
            if D.exit or p.logout then break end
        end
    end
    return table.concat(result),code
end
function D.exec(p,s)
    p.depth=(p.depth or 0)+1
    if p.depth>12 or #s>32768 then p.depth=p.depth-1 return "DSH depth or size limit\n",2 end
    local ok,out,code=pcall(execute,p,s)
    p.depth=p.depth-1
    if not ok then p.env["?"]="2" return "dsh: "..tostring(out).."\n",2 end
    return out,code
end
function D.shell(p)
    p.logout=false
    p.temporary={}
    local function complete(line)
        local part=line:match("([^%s]*)$")
        local choices={}
        local function add(x)
            if x:sub(1,#part)==part then choices[#choices+1]=x:sub(#part+1) end
        end
        if line==part then for k in pairs(D.commands) do add(k) end end
        local ok,files=pcall(V.list,p,".")
        if ok then for _,x in ipairs(files) do add(x) end end
        table.sort(choices)
        return choices
    end
    while not D.exit and not p.logout do
        local prompt=p.env.PS1 or "$USER@$HOSTNAME:$PWD"
        write((prompt:gsub("%$([%w_]+)",p.env))..(p.u.uid==0 and "# " or "$ "))
        local s=read(nil,p.history,complete)
        if s:find("%S") then
            if not s:match("^%s") and not s:lower():find("discord",1,true) and not s:find("://",1,true) then
                p.history[#p.history+1]=s
                if #p.history>80 then table.remove(p.history,1) end
            end
            local out=D.exec(p,s)
            if #out>0 then write(out) if out:sub(-1)~="\n" then print() end end
            p.count=(p.count or 0)+1
            if p.count%8==0 then pcall(V.write,p,p.u.home.."/.history",table.concat(p.history,"\n")) end
        end
    end
    pcall(V.write,p,p.u.home.."/.history",table.concat(p.history,"\n"))
    V.cleanup(p)
end
D.cmd("dsh","FILE [args]","Run a DSH script with $1 to $9.",function(p,a)
    return script(p,V.read(p,table.remove(a,1)),a)
end,1)
D.cmd("fn alias","NAME BODY","Define a function with positional arguments or a word alias.",function(p,a,_,name)
    assert(a[1]:match("^[%w_]+$"),"Bad name")
    local t=name=="fn" and p.functions or p.alias
    t[a[1]]=a[2]
end,2,2)
D.cmd("if","TEST THEN [ELSE]","Run quoted commands conditionally.",function(p,a)
    local _,rc=D.exec(p,a[1])
    return D.exec(p,rc==0 and a[2] or (a[3] or ""))
end,2,3)
D.cmd("repeat","N BODY","Repeat a quoted command up to 100 times. $i is the counter.",function(p,a)
    local n=tonumber(a[1])
    assert(n and n%1==0 and n>0 and n<=100,"Bad count")
    local out={}
    for i=1,n do
        p.env.i=tostring(i)
        out[i]=D.exec(p,a[2])
        if D.exit or p.logout then break end
        if i%10==0 then D.pause() end
    end
    return table.concat(out)
end,2,2)
