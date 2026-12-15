-- Session-only bot client. No personal account authorization or automatic writes.
local D=...
local T=D.ext("dgtk")
local min,max=math.min,math.max
local band,bor,bnot=bit32.band,bit32.bor,bit32.bnot
local function time() return os.epoch("utc")/1000 end
local function id(n)
    assert(type(n)=="string" and n:match("^%d+$") and #n<=22,"Invalid Discord ID")
    return n
end
-- Keep low permission bits without losing precision converting large decimal flags.
local function flags(value)
    local n=0
    for digit in tostring(value or ""):gmatch("%d") do n=(10*n+tonumber(digit))%131072 end
    return n
end
local function permitted(channel,guild,member,bot)
    local ids={[guild.id]=true}
    for _,v in ipairs(member.roles) do ids[v]=true end
    local bits=0
    for _,role in ipairs(guild.roles) do
        if ids[role.id] then bits=bor(bits,flags(role.permissions)) end
    end
    if band(bits,8)~=0 or guild.owner_id==bot.id then return true end
    for stage=1,3 do
        local allow,deny=0,0
        for _,o in ipairs(channel.permission_overwrites or {}) do
            if (stage==1 and o.id==guild.id) or (stage==2 and o.id~=guild.id and o.type==0 and ids[o.id])
                or (stage==3 and o.type==1 and o.id==bot.id) then
                allow,deny=bor(allow,flags(o.allow)),bor(deny,flags(o.deny))
            end
        end
        bits=bor(band(bits,bnot(deny)),allow)
    end
    return band(bits,66560)==66560
end
local emojis={["+1"]="\240\159\145\141",heart="\226\157\164",smile="\240\159\152\132",fire="\240\159\148\165"}
local function display(s)
    for name,raw in pairs(emojis) do s=s:gsub(raw,":"..name..":") end
    return (s:gsub("<a?:([%w_]+):%d+>",":%1:"):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]",":emoji:"):gsub("%c"," "))
end
local function quoted(s) return textutils.serializeJSON(s) end
local function encode(s) return (s:gsub("[^%w]",function(c) return ("%%%02X"):format(c:byte()) end)) end
local limitUntil=0
local function call(token,method,path,body)
    if time()<limitUntil then error("Cooling down. Retry later.",0) end
    local status,raw,head=D.net.discord(method,path,token,body)
    if status==429 or tonumber(head["x-ratelimit-remaining"])==0 then
        limitUntil=time()+max(.5,tonumber(head["retry-after"]) or tonumber(head["x-ratelimit-reset-after"]) or 15)+.25
    end
    if status==401 then error("Authentication denied",0) end
    if status==403 then error("Channel access denied",0) end
    if status==429 then error("Rate limited",0) end
    assert(status>=200 and status<300,status==0 and "Connection lost" or "Discord HTTP "..status)
    if not raw or raw=="" then return {} end
    return assert(textutils.unserializeJSON(raw,{parse_empty_array=false}),"Invalid API response")
end
local function formatMessage(msg)
    local sender=msg.author or {}
    local role=msg.webhook_id and " [hook]" or sender.bot and " [bot]" or ""
    local stamp=(msg.timestamp or ""):sub(6,16):gsub("T"," ")
    local out={stamp.." "..(sender.username or "?")..role,display(msg.content or "")}
    for _,a in ipairs(msg.attachments or {}) do out[#out+1]="File: "..a.filename end
    for _,e in ipairs(msg.embeds or {}) do out[#out+1]=(e.title or "").." "..(e.description or ""):sub(1,180).." "..(e.url or "") end
    for _,r in ipairs(msg.reactions or {}) do out[#out+1]=display(r.emoji.name or "?").." x"..r.count end
    return table.concat(out,"\n")
end
return function(w)
    local m=w.wm
    local token,bot,guild,channel
    local guilds,channels,messages={},{},{}
    local state,interval,nextPoll,unread="Disconnected",5,math.huge,0
    local field=T.field("")
    local scroll,reply,query,selected=0,nil,"",nil
    local function failure(err)
        state=tostring(err):gsub("^.-:%d+: ","")
        if state:find("Authentication denied",1,true) then token=nil nextPoll=math.huge
        elseif state:find("access denied",1,true) then nextPoll=math.huge
        else
            interval=min(120,interval*2)
            nextPoll=max(time()+interval,limitUntil)
        end
    end
    local function request(fn,accept)
        assert(token,"Connect a bot first")
        assert(not w.busy,"Request in progress")
        state="Connecting"
        w:work(fn,function(ok,value)
            if not ok then failure(value) return end
            state="Online"
            accept(value)
        end)
    end
    local function merge(batch,older)
        local seen,combined={},{}
        for _,message in ipairs(messages) do seen[message.id]=true end
        local fresh=0
        for _,msg in ipairs(batch) do if not seen[msg.id] then fresh=fresh+1 end end
        seen={}
        for _,group in ipairs(older and {messages,batch} or {batch,messages}) do
            for _,msg in ipairs(group) do
                if not seen[msg.id] then combined[#combined+1]=msg seen[msg.id]=true end
            end
        end
        if #messages>0 and not older and fresh>0 then
            if m:active()~=w or scroll>0 then unread=unread+fresh end
            if not m.safe then m:notify("#"..channel.name.." +"..fresh,true) end
        end
        while #combined>80 do table.remove(combined,older and 1 or #combined) end
        messages=combined
        if older then scroll=scroll+max(1,w.h-5) end
        interval=fresh>0 and 5 or min(45,interval+5)
        nextPoll=max(time()+interval,limitUntil)
    end
    local function poll(older)
        assert(channel,"Choose a channel")
        local path="/channels/"..id(channel.id).."/messages?limit=20"
        if older and #messages>0 then path=path.."&before="..id(messages[#messages].id) end
        request(function() return call(token,"GET",path) end,function(data) merge(data,older) end)
    end
    local function chooseChannel(i)
        assert(not w.busy,"Request in progress")
        channel=assert(channels[i])
        messages,scroll,unread,selected,reply={},0,0,nil,nil
        nextPoll=time()
        poll()
    end
    local function chooseGuild(i)
        assert(not w.busy,"Request in progress")
        guild=assert(guilds[i])
        channel,channels,messages,nextPoll=nil,{},{},math.huge
        local base="/guilds/"..id(guild.id)
        request(function()
            local details=call(token,"GET",base)
            local self=call(token,"GET",base.."/members/"..id(bot.id))
            local list=call(token,"GET",base.."/channels")
            local out={}
            for _,c in ipairs(list) do
                if (c.type==0 or c.type==5) and permitted(c,details,self,bot) then out[#out+1]=c end
            end
            table.sort(out,function(a,b) return (a.position or 0)<(b.position or 0) end)
            return out
        end,function(data)
            channels=data
            if #data==0 then state="No readable channels" end
        end)
    end
    local function list(kind)
        local labels={}
        for i,v in ipairs(kind=="Servers" and guilds or channels) do labels[i]=v.name end
        w:menu(kind,labels,kind=="Servers" and chooseGuild or chooseChannel)
    end
    local function connect()
        assert(not w.busy,"Wait for the pending request")
        w:ask("Bot token / session only","",function(s)
            assert(#s>0 and #s<=256 and s:match("^[%w_.%-]+$"),"Invalid bot token")
            token=s
            messages,guilds,channels,channel,guild,reply,selected={},{},{},nil,nil,nil,nil
            nextPoll=math.huge
            request(function()
                local me=call(token,"GET","/users/@me")
                assert(me.bot==true,"Bot required")
                local servers=call(token,"GET","/users/@me/guilds?limit=100")
                return {me,servers}
            end,function(pair)
                bot,guilds=pair[1],pair[2]
                if #guilds>0 then list("Servers") else state="No authorized guilds" end
            end)
        end,true)
    end
    local function send()
        assert(channel and #field.value>0 and #field.value<=1900,"Choose a channel and enter 1-1900 bytes")
        local text=field.value
        local target=id(channel.id)
        w:confirm("Bot post to #"..channel.name.."?",function()
            local ref=reply and ',"message_reference":{"message_id":"'..id(reply.id)..'"}' or ""
            local body='{"allowed_mentions":{"parse":[],"replied_user":false},"content":'..quoted(text)..ref..'}'
            request(function() return call(token,"POST","/channels/"..target.."/messages",body) end,function(result)
                field,reply=T.field(""),nil
                scroll=0
                merge({result})
            end)
        end)
    end
    local function react(message)
        local choices={"+1","heart","smile","fire"}
        w:menu("Reaction",choices,function(i)
            w:menu("As bot",{"Add","Remove own"},function(which)
                local path="/channels/"..id(channel.id).."/messages/"..id(message.id).."/reactions/"..encode(emojis[choices[i]]).."/@me"
                request(function() return call(token,which==1 and "PUT" or "DELETE",path) end,
                    function() nextPoll=max(time()+1,limitUntil) end)
            end)
        end)
    end
    local function inspect(message)
        selected=message
        local actions={"Reply","Reaction","Avatar","Copy text"}
        local media={}
        for _,a in ipairs(message.attachments or {}) do
            actions[#actions+1]=a.filename media[#media+1]=a
        end
        local content=message.content or ""
        for _,embed in ipairs(message.embeds or {}) do content=content.." "..(embed.url or "") end
        for url in content:gmatch("https?://[^%s<>]+") do
            actions[#actions+1]="Link "..url media[#media+1]={link=url}
        end
        w:menu(message.author.username,actions,function(i)
            if i==1 then reply=message
            elseif i==2 then react(message)
            elseif i==3 then
                local a=message.author
                assert(a.avatar and a.avatar:match("^[%w_]+$"),"No custom avatar")
                m:open("viewer","https://cdn.discordapp.com/avatars/"..id(a.id).."/"..a.avatar..".png?size=64")
            elseif i==4 then m.clip.text=message.content
            else
                local a=media[i-4]
                if a.link then m:open("browser",a.link) return end
                assert(a.url:match("^https://cdn%.discordapp%.com/") or a.url:match("^https://media%.discordapp%.net/"),"Unsupported attachment host")
                w:menu(a.filename,{"View image","Play audio","Save as"},function(op)
                    if op==1 then m:open("viewer",a.url)
                    elseif op==2 then m:open("media",a.url)
                    else w:ask("New local file",a.filename:match("[^/]+$"),function(path)
                        w:work(function() return D.net.download(w.p,a.url,path) end,function(ok) m:notify(ok and "Saved" or "Download failed") end)
                    end) end
                end)
            end
        end)
    end
    -- A separate, explicitly confirmed post. Never retain a URL for later sends.
    local function webhook()
        assert(not w.busy,"Wait for request")
        w:ask("Webhook URL / private worlds only","",function(url)
            assert(url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-%.]+$"),"Expected Discord webhook")
            w:ask("Post as webhook (no bot)","",function(msg)
                assert(#msg>0 and #msg<=1900,"Message must be 1-1900 bytes")
                w:confirm("Send as webhook "..url:match("/(%d+)/").."?",function()
                    w:work(function() D.net.webhook(url,msg) end,function(ok)
                        m:notify(ok and "Webhook sent" or "Webhook failed. Check access.")
                    end)
                end)
            end)
        end,true)
    end
    local function options()
        w:menu("Discord",{"Connect bot","Servers","Channels","Older","Refresh","Find","Reply / files","Cancel reply","Disconnect","Webhook (no bot)"},function(i)
            if i==1 then connect()
            elseif i==2 then list("Servers")
            elseif i==3 then list("Channels")
            elseif i==4 then poll(true)
            elseif i==5 then poll()
            elseif i==6 then w:ask("Search cached messages",query,function(s) query=s:lower() scroll=0 end)
            elseif i==7 then inspect(assert(selected or messages[1],"No message"))
            elseif i==8 then reply=nil
            elseif i==10 then webhook()
            else
                assert(not w.busy,"Wait for request")
                token,bot,guild,channel,selected,reply=nil,nil,nil,nil,nil,nil
                messages,guilds,channels,field={},{},{},T.field("")
                state,nextPoll="Disconnected",math.huge
            end
        end)
    end
    local function draw(ui)
        local side=ui.w>=38 and 12 or 0
        ui:bar(1,{{"Menu",options},{"S",function() list("Servers") end},{"#",function() list("Channels") end},
            {"Old",function() poll(true) end},{"Sync",function() poll() end},{"Bot",connect},{"Webhook",webhook}})
        local label=channel and "#"..channel.name or (guild and guild.name or "Discord")
        ui:label(1,2,label.." "..state.." "..(unread>0 and "+"..unread or ""),"9")
        if side>0 then
            local split=math.max(1,math.floor((ui.h-4)/3))
            for i=1,math.min(split,#guilds) do
                ui:button(1,i+2,("@"..guilds[i].name):sub(1,side-1),function() chooseGuild(i) end,guilds[i]==guild)
            end
            for i=1,math.min(ui.h-4-split,#channels) do
                ui:button(1,i+2+split,("#"..channels[i].name):sub(1,side-1),function() chooseChannel(i) end,channels[i]==channel)
            end
        end
        local lines,refs={},{}
        for i=#messages,1,-1 do
            local message=messages[i]
            local raw=formatMessage(message)
            if raw:lower():find(query,1,true) then
                for _,s in ipairs(D.tui.wrap(raw,ui.w-side-1)) do
                    lines[#lines+1]=s refs[#refs+1]=message
                end
            end
        end
        local height=ui.h-4
        scroll=max(0,min(scroll,#lines-height))
        ui:list(1+side,3,ui.w-side,height,lines,max(0,#lines-height-scroll),nil,function(i) inspect(refs[i]) end)
        ui:label(1,ui.h-1,reply and "Reply to "..reply.author.username or (bot and "BOT "..bot.username or "Menu > Connect"),"8")
        field:draw(ui,1,ui.h,ui.w-6)
        ui:button(ui.w-4,ui.h,"Send",send,true)
    end
    return {live=true,draw=draw,tick=function()
        local clear=m:active()==w and scroll==0 and unread>0
        if clear then unread=0 end
        if channel and token and not w.busy and not w.modal and time()>=nextPoll and time()>=limitUntil then poll()
        elseif not clear then return false end
    end,event=function(e,k,x,y,_,mods)
        if e=="mouse_scroll" then scroll=max(0,scroll-k*2)
        elseif e=="key" and k==keys.enter then send()
        elseif e=="key" and k==keys.tab then options()
        else field:edit(e,k,mods,m.clip) end
    end,dispose=function() token=nil messages={} end}
end
