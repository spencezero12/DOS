local D=...
local N={requests=0,bytes=0,active={},enabled=D.read("/etc/http","on"):match("^on")~=nil}
D.net=N
function N.url(s)
    assert(type(s)=="string" and #s<=2048 and not s:find("[%s%c\\]"),"Invalid URL")
    local host=s:match("^https?://([^/?#]+)")
    assert(host and host:match("^[%w%.%-]+:?%d*$") and not host:find("@"),"Expected http(s) URL without credentials")
    return (s:gsub("#.*$",""))
end
function N.resolve(base,link)
    link=link:gsub("&amp;","&")
    if link:match("^//") then link=base:match("^https?:")..link end
    if link:match("^[%a][%w+.-]*:") then return (N.url(link)) end
    local origin=assert(base:match("^https?://[^/?#]+"))
    local path=base:sub(#origin+1):gsub("[?#].*$","")
    if link:sub(1,1)=="?" then return (N.url(origin..path..link)) end
    if link:sub(1,1)~="/" then link=(path:match("^.*/") or "/")..link end
    local suffix=link:match("[?#].*$") or ""
    local parts={}
    for x in link:gsub("[?#].*$",""):gmatch("[^/]+") do
        if x==".." then if #parts>0 then table.remove(parts) end
        elseif x~="." then parts[#parts+1]=x end
    end
    local path2="/"..table.concat(parts,"/")
    if path2~="/" and link:match("^[^?]*/%??$") then path2=path2.."/" end
    return (N.url(origin..path2..suffix))
end
local function once(url,limit,headers,body,method,token)
    local opts={url=url,binary=true,timeout=12,redirect=false,headers=headers or {},body=body,method=method}
    local ok,h,_,bad=pcall(body and http.post or http.get,opts)
    if not ok then error("HTTP request interrupted or refused",0) end
    h=h or bad
    assert(h,"HTTP unavailable, denied or timed out")
    local success,code,data,head=pcall(function()
        assert(not token or not token.cancel,"Cancelled")
        local code=h.getResponseCode()
        local head={}
        for k,v in pairs(h.getResponseHeaders()) do head[k:lower()]=v end
        if code==429 then
            local raw=h.read(2048) or ""
            local json=textutils.unserializeJSON(raw)
            if type(json)=="table" then head["retry-after"]=head["retry-after"] or json.retry_after end
        end
        if code<200 or code>=300 then return code,"",head end
        assert((tonumber(head["content-length"]) or 0)<=limit,"Download too large")
        local t,n={},0
        while true do
            local chunk=h.read(8192)
            if not chunk or #chunk==0 then break end
            n=n+#chunk
            assert(n<=limit,"Download too large")
            t[#t+1]=chunk
        end
        if head["content-length"] and not head["content-encoding"] then
            assert(n==tonumber(head["content-length"]),"Truncated download")
        end
        return code,table.concat(t),head
    end)
    h.close()
    assert(success,code)
    return code,data,head
end
function N.request(url,limit,headers,body,token)
    assert(N.enabled and http and http.get,"HTTP disabled in DOS or CC:Tweaked")
    url=N.url(url)
    for i=1,5 do
        assert(not N.active[url],"Request already running")
        N.active[url]=D.process.current and D.process.current.pid or true
        N.requests=N.requests+1
        local ok,status,data,head=pcall(once,url,limit or 262144,headers,body,nil,token)
        N.active[url]=nil
        if not ok then error(headers and "Private request failed" or status,0) end
        if status>=200 and status<300 then
            N.bytes=N.bytes+#data
            return data,head,url
        end
        if status==429 then error("HTTP 429. Wait before retrying.",0) end
        assert(not headers and not body and status>=300 and status<400 and head.location,"HTTP "..status)
        local target=N.resolve(url,head.location)
        assert(not url:match("^https:") or target:match("^https:"),"HTTPS downgrade blocked")
        url=target
    end
    error("Too many redirects")
end
function N.download(p,url,path)
    assert(not D.fs.exists(p,path),"Destination exists")
    local data=N.request(url,524288)
    assert(not D.fs.exists(p,path),"Destination changed")
    D.fs.write(p,path,data)
    return ("%d bytes saved to %s\n"):format(#data,path)
end


-- Authenticated requests never redirect or return server error text to the console.
function N.discord(method,path,token,body)
    assert(N.enabled and http and http.get,"HTTP disabled")
    assert(({GET=true,POST=true,PUT=true,DELETE=true})[method] and path:sub(1,1)=="/","Invalid Discord operation")
    assert(token:match("^[%w_.%-]+$") and #token<=256,"Use a bot token")
    local url="https://discord.com/api/v10"..path
    assert(not N.active[url],"Request busy")
    local headers={Authorization="Bot "..token,["Content-Type"]="application/json"}
    N.active[url]=D.process.current and D.process.current.pid or true
    N.requests=N.requests+1
    local ok,status,s,head=pcall(once,url,262144,headers,body,method)
    N.active[url]=nil
    if not ok then return 0,nil,{} end
    N.bytes=N.bytes+#s
    return status,s,head
end
