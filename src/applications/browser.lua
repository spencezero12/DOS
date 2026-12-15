local D=...
local G,T,N=D.ext("dpx"),D.ext("dgtk"),D.net
local min,max=math.min,math.max
local function document(raw,base)
    -- Keep the original link numbering, inserting only inert layout hints.
    local styles={red="6",blue="b",green="5",yellow="4",purple="a",cyan="9",white="0"}
    raw=raw:gsub("<[hH]([1-6])[^>]*>","<p>\1# "):gsub("<[lL][iI][^>]*>","<br>* ")
        :gsub("<[tT][dDhH][^>]*>"," | "):gsub("<[hH][rR][^>]*>","<br>------------------<br>")
        :gsub("<[pP]([^>]*)>",function(attrs)
            local color=attrs:lower():match("color%s*:%s*(%a+)")
            local edge=attrs:find("border",1,true) and "| " or ""
            return "<p>"..(styles[color] and "\2"..styles[color] or "")..edge
        end)
    return N.html(raw,base)
end
return function(w,arg)
    local p,m=w.p,w.wm
    local tabs,t={},nil
    local cache=G.cache(131072)
    local marksPath=p.u.home.."/.bookmarks"
    local marks=D.fs.exists(p,marksPath) and D.lines(D.fs.read(p,marksPath)) or {}
    local function new()
        assert(#tabs<5,"Five tabs maximum")
        t={history={},at=0,url="",text="DOS Browser\nOpen a URL with Go or Enter.\nTab opens the page menu.",links={},scroll=0,zoom=1}
        tabs[#tabs+1]=t
    end
    local function loadPage(url,mode)
        assert(not w.busy,"Loading a page")
        local tab=t
        local localPath=url:sub(1,1)=="/"
        if not localPath and not url:match("^https?://") then url="https://"..url end
        tab.error=nil
        local function fetch()
            local hit=mode~="reload" and cache:get(url)
            if hit then return hit end
            local data,head,base
            if localPath then data,head,base=D.fs.read(p,url),{},url
            else data,head,base=N.request(url,524288) end
            local kind=(head["content-type"] or ""):lower()
            if kind:find("image/",1,true) or data:sub(1,4)=="\137PNG" then return {image={path=base,bytes=data}} end
            assert(#data<=262144,"Text page exceeds 256 KiB")
            assert(not data:find("%z"),"Binary file. Save it instead.")
            local text,links=data,{}
            if kind:find("html") or data:find("<[Hh][Tt][Mm][Ll]") or base:match("%.html?$") then
                text,links=document(data,base)
            end
            return cache:put(url,{url=base,text=text,links=links},#data+#text)
        end
        w:work(fetch,function(ok,r)
            if not ok then tab.error=tostring(r) return end
            if r.image then m:open("viewer",r.image) return end
            if not mode then
                while #tab.history>tab.at do table.remove(tab.history) end
                tab.history[#tab.history+1]=r.url
                if #tab.history>32 then table.remove(tab.history,1) end
                tab.at=#tab.history
            elseif type(mode)=="number" then tab.at=mode end
            tab.url,tab.text,tab.links,tab.scroll,tab.mark=r.url,r.text,r.links,0,nil
        end)
    end
    local function go() w:ask("Address",t.url,function(url) loadPage(url) end) end
    local function history(step)
        local n=t.at+step
        if t.history[n] then loadPage(t.history[n],n) end
    end
    local function follow(i)
        local link=assert(t.links[i],"Link not found")
        if link.image then m:open("viewer",link.url) else loadPage(link.url) end
    end
    local function links(save)
        local items,urls={},{}
        if save and t.url~="" then items[1]="Current page" urls[1]=t.url end
        for i,link in ipairs(t.links) do
            items[#items+1]=i.." "..(link.image and "IMG " or "")..link.url
            urls[#urls+1]=link.url
        end
        w:menu(save and "Download" or "Links",items,function(i)
            if not save then follow(i) return end
            local url=urls[i]
            w:ask("Save as",url:match("/([^/?]+)%??[^/]*$") or "download",function(path)
                w:work(function() return N.download(p,url,path) end,function(ok,result)
                    m:notify(ok and result or "Download failed. Check space and filename.")
                end)
            end)
        end)
    end
    local function menu()
        w:menu("Browser",{"New tab","Close tab","Links / images","Download","Find","Bookmark page","Bookmarks","Reload","Logical zoom","History","Copy page URL","Clear cache"},function(i)
            if i==1 then new() go()
            elseif i==2 then
                for j,v in ipairs(tabs) do if v==t then table.remove(tabs,j) break end end
                if #tabs==0 then new() else t=tabs[1] end
            elseif i==3 or i==4 then links(i==4)
            elseif i==5 then
                w:ask("Search page","",function(q)
                    for n,s in ipairs(t.lines) do
                        if s:lower():find(q:lower(),1,true) then t.scroll=n-1 t.mark=n t.last=n return end
                    end
                    m:notify("No match")
                end)
            elseif i==6 then
                assert(t.url~="" and not t.url:find("?",1,true),"Skip private query URLs")
                marks[#marks+1]=t.url
                if #marks>30 then table.remove(marks,1) end
                D.fs.write(p,marksPath,table.concat(marks,"\n"))
            elseif i==7 then w:menu("Bookmarks",marks,function(j) loadPage(marks[j]) end)
            elseif i==8 then loadPage(t.url,"reload")
            elseif i==9 then t.zoom=t.zoom%3+1
            elseif i==10 then w:menu("History",t.history,function(j) loadPage(t.history[j],j) end)
            elseif i==11 then m.clip.text=t.url
            else cache=G.cache(131072) end
        end)
    end
    local function draw(ui)
        local labels,active={},1
        for i,tab in ipairs(tabs) do
            labels[i]=i.." "..(tab.url:match("://([^/]+)") or "Page")
            if tab==t then active=i end
        end
        ui:tabs(1,labels,active,function(i) t=tabs[i] end)
        ui:bar(2,{{"<",function() history(-1) end},{">",function() history(1) end},{"Go",go},{"Menu",menu},
            {"Links",function() links() end},{"Save",function() links(true) end},{"Reload",function() loadPage(t.url,"reload") end}})
        ui:button(1,3,((w.busy and "... " or "")..t.url..(" "):rep(ui.w)):sub(1,ui.w),go)
        local width=max(12,ui.w-1-(t.zoom-1)*4)
        local lines=D.tui.wrap(t.error or t.text,width)
        t.lines=lines
        t.scroll=max(0,min(t.scroll,#lines-ui.h+3))
        for j=1,ui.h-3 do
            local i=t.scroll+j
            local s=lines[i] or ""
            local link=tonumber(s:match("%[(%d+)"))
            local ink=s:match("\2(%x)") or (s:find("\1",1,true) and "a") or (link and "9" or "0")
            s=s:gsub("\1",""):gsub("\2%x","")
            local selected=t.mark and i>=min(t.mark,t.last) and i<=max(t.mark,t.last)
            ui:label(1,j+3,s,selected and "f" or ink,selected and "3" or "d")
            if link and t.links[link] then ui:area(1,j+3,ui.w,1,function() follow(link) end) end
        end
    end
    new()
    if arg then loadPage(arg) end
    return {draw=draw,event=function(e,k,x,y,_,mods)
        if e=="mouse_scroll" then t.scroll=t.scroll+k*2
        elseif (e=="mouse_click" or e=="mouse_drag") and y>=4 then
            t.last=min(#t.lines,t.scroll+y-3)
            if e=="mouse_click" then t.mark=t.last end
        elseif e=="key" then
            if k==keys.enter then go() elseif k==keys.tab then menu()
            elseif k==keys.up then t.scroll=t.scroll-1 elseif k==keys.down then t.scroll=t.scroll+1
            elseif k==keys.backspace then history(-1)
            elseif k==keys.c and mods.ctrl and t.mark then
                m.clip.text=table.concat(t.lines,"\n",min(t.mark,t.last),max(t.mark,t.last)):gsub("\1",""):gsub("\2%x","")
            end
        end
    end}
end
