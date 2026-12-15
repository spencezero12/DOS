local D=...
local N,U=D.net,D.tui
-- CC glyphs use single bytes. Keep URL bytes intact and convert only visible text.
function N.text(s,kind)
    if not (kind and (kind:find("8859%-1") or kind:find("1252"))) then
        s=s:gsub("\226\128[\147\148]","-"):gsub("\226\128[\152\153]","'"):gsub("\226\128[\156\157]",'"')
        s=s:gsub("[\240-\244][\128-\191][\128-\191][\128-\191]","?")
            :gsub("[\224-\239][\128-\191][\128-\191]","?")
            :gsub("([\194-\223])([\128-\191])",function(a,b)
                local n=(a:byte()-192)*64+b:byte()-128
                return n>=160 and n<=255 and string.char(n) or "?"
            end)
    end
    return s
end
local function entities(s)
    local names={amp="&",quot='"',apos="'",lt="<",gt=">",nbsp=" ",ndash="-",mdash="-",hellip="...",
        aacute="\225",eacute="\233",iacute="\237",oacute="\243",uacute="\250",ntilde="\241",uuml="\252",
        Aacute="\193",Eacute="\201",Iacute="\205",Oacute="\211",Uacute="\218",Ntilde="\209",copy="\169"}
    return (s:gsub("&([#%w]+);",function(k)
        local n=tonumber(k:match("^#(%d+)$") or "") or tonumber(k:match("^#[xX](%x+)$") or "",16)
        if n then return n>=32 and n<=255 and string.char(n) or "?" end
        return names[k]
    end))
end
function N.html(s,base,block,kind)
    s=s:gsub("[\1-\8]"," "):gsub("<!%-%-.-%-%->",""):gsub("<[sS][cC][rR][iI][pP][tT].-</[sS][cC][rR][iI][pP][tT]%s*>","")
        :gsub("<[sS][tT][yY][lL][eE].-</[sS][tT][yY][lL][eE]%s*>",""):gsub("%s+"," ")
    local links={}
    s=s:gsub("<([^<>]-)>",function(tag)
        local name=tag:lower():match("^/?([%w]+)")
        if block and name and tag:sub(1,1)~="/" then
            local layout=block(name,tag)
            if layout then return layout end
        end
        if (name=="a" or name=="img") and #links<100 then
            local key=name=="a" and "[hH][rR][eE][fF]" or "[sS][rR][cC]"
            local value=tag:match("%s"..key.."%s*=%s*\"([^\"]+)\"") or tag:match("%s"..key.."%s*=%s*'([^']+)'")
                or tag:match("%s"..key.."%s*=%s*([^%s]+)")
            if value and value:sub(1,1)~="#" then
                local ok,url=pcall(N.resolve,base,entities(value))
                if ok then
                    links[#links+1]={url=url,image=name=="img"}
                    if block and name=="img" then return ("\n[%d img]\n"):format(#links) end
                    return (" [%d%s] "):format(#links,name=="img" and " img" or "")
                end
            end
        end
        if name and (name:match("^h%d$") or name=="p" or name=="div" or name=="br" or name=="li" or name=="tr") then return "\n" end
        return " "
    end)
    return entities(N.text(s,kind):gsub(" +"," "):gsub("\n +","\n"):gsub("\n\n+","\n\n")),links
end
local function view(data,side,mode)
    if not D.image then D.module("apps/image") end
    D.image.view(data,side,mode)
end
D.cmd("browser","URL","Browse static HTML and text. Enter opens numbered links, F2 saves, Q goes back.",function(p,a)
    local stack,url={},a[1]
    while url do
        local data,head,base=N.request(url)
        local kind=(head["content-type"] or ""):lower()
        if kind:match("^image/") or data:sub(1,4)=="\137PNG" then
            view(data)
            url=table.remove(stack)
        else
            assert(not data:find("%z"),"Binary file. Use wget.")
            local s,links=data,{}
            if kind:find("html") or data:find("<[Hh][Tt][Mm][Ll]") then s,links=N.html(data,base) end
            local target=U.page(base,s,"Enter:link F2:save Q:back",function(k)
                if k==keys.enter or k==keys.f2 then
                    local n=tonumber(U.input("Link # (0 page)"))
                    local dest=n==0 and base or (links[n] or {}).url
                    if not dest then return end
                    if k==keys.f2 then
                        local path=U.input("Save as")
                        if path~="" then N.download(p,dest,path) end
                    elseif n~=0 then return dest end
                end
            end)
            if target then
                if #stack>=20 then table.remove(stack,1) end
                stack[#stack+1]=base
                url=target
            else url=table.remove(stack) end
        end
    end
end,1,1,true)
D.cmd("image","PATH_OR_URL [MONITOR] [fast|quality]","View PNG, BMP, PPM or NFP. +/- zoom, arrows pan, F changes quality, Q closes.",function(p,a)
    local data=a[1]:match("^https?://") and N.request(a[1],524288) or D.fs.read(p,a[1])
    local side,mode=a[2],a[3]
    if not mode and (side=="fast" or side=="quality") then mode,side=side,nil end
    assert(not mode or mode=="fast" or mode=="quality","Use fast or quality")
    view(data,side,mode)
end,1,3,true)
function N.webhook(url,msg)
    assert(#url<=512 and url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-%.]+$"),"Expected Discord webhook")
    assert(#msg>0 and #msg<=1900,"Message must be 1-1900 bytes")
    local payload='{"allowed_mentions":{"parse":[]},"content":'..textutils.serializeJSON(msg)..'}'
    N.request(url.."?wait=true",65536,{["Content-Type"]="application/json"},payload)
end
D.cmd("discord","read CHANNEL_ID | send","Read with a bot or send via webhook. Credentials are prompted and never saved.",function(_,a)
    local h={["Content-Type"]="application/json"}
    if a[1]=="read" then
        assert(a[2] and a[2]:match("^%d+$") and #a[2]<=22,"Channel ID required")
        local token=D.users.secret("Bot token: ")
        assert(token:match("^[%w_.%-]+$"),"Invalid bot token")
        h.Authorization="Bot "..token
        local raw=N.request("https://discord.com/api/v10/channels/"..a[2].."/messages?limit=10",131072,h)
        local messages=assert(textutils.unserializeJSON(raw),"Invalid response")
        local lines={}
        for i=#messages,1,-1 do
            local m=messages[i]
            lines[#lines+1]=(m.author.username or "?").."> "..(m.content~="" and m.content or "[no text]")
        end
        U.page("Discord",table.concat(lines,"\n"))
    elseif a[1]=="send" and not a[2] then
        local url=D.users.secret("Webhook URL: ")
        assert(url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-%.]+$"),"Expected Discord webhook")
        write("Message: ")
        local msg=read()
        assert(#msg>0 and #msg<=1900,"Message must be 1-1900 bytes")
        write("Send to Discord? [y/N] ")
        if read():lower()~="y" then return "Cancelled\n" end
        N.webhook(url,msg)
        return "Sent\n"
    else error("Use discord read CHANNEL_ID or discord send") end
end,1,2,true)
