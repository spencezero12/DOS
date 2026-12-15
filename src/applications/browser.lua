local D=...
local G,T,N=D.ext("dpx"),D.ext("dgtk"),D.net
local min,max=math.min,math.max
local colors={red="6",blue="b",green="5",yellow="4",purple="a",cyan="9",white="0",black="f",orange="1"}
local function document(raw,base,kind)
    local styles={}
    local function block(name,tag)
        if name=="td" or name=="th" then return " | " end
        if name=="hr" then return "\n------------------\n" end
        local heading=name:match("^h[1-6]$")
        if not heading and name~="li" and name~="p" and name~="div" then return end
        local css={}
        for key,val in tag:lower():gmatch("([%a%-]+)%s*:%s*([%w#%-]+)") do css[key]=val end
        local large=heading or css["font-size"]=="large" or (tonumber((css["font-size"] or ""):match("^%d+")) or 0)>=20
        local mark=large and "# " or name=="li" and "* " or ""
        if #styles>=512 then return "\n"..mark end
        local edge=css.border and css.border~="none" and css.border~="0"
        local margin=tonumber((css["margin-left"] or css.margin or ""):match("^%d+")) or 0
        styles[#styles+1]={ink=colors[css.color] or (large and "a"),paper=colors[css.background or css["background-color"]],
            left=min(4,margin)+(edge and 2 or 0),edge=edge,align=css["text-align"]}
        return "\n\1"..#styles.."\2"..mark
    end
    local text,links=N.html(raw,base,block,kind)
    return text,links,styles
end
local function layout(t,width)
    if t.width==width and t.lines then return t.lines end
    local lines,rows={},{}
    local started=os.epoch("utc")
    for line in ((t.error or t.text).."\n"):gmatch("([^\n]*)\n") do
        local id=line:match("^\1(%d+)\2")
        local style=id and t.styles[tonumber(id)] or {}
        if id then line=line:sub(#id+3) end
        local left=style.left or 0
        local size=width-left
        local at=1
        repeat
            local stop=min(#line,at+size-1)
            if stop<#line then stop=at+(line:sub(at,stop):match("^.*()%s") or size)-1 end
            local part=line:sub(at,stop)
            local pad=style.align=="center" and math.floor((size-#part)/2) or style.align=="right" and size-#part or 0
            lines[#lines+1]=(" "):rep(left-(style.edge and 2 or 0))..(style.edge and "| " or "")..(" "):rep(pad)..part
            rows[#lines]=style
            local number=tonumber(part:match("^%[(%d+) img%]"))
            if number and t.preview and number==t.preview.n then
                for j=1,t.preview.canvas.h do
                    lines[#lines+1]="" rows[#lines]={photo=j}
                end
            end
            if #lines>=4096 then break end
            if #lines%64==0 and os.epoch("utc")-started>=35 then D.pause() started=os.epoch("utc") end
            at=stop+1
        until at>#line
        if #lines>=4096 then lines[#lines]="[Display limit. Save for full page.]" break end
    end
    t.lines,t.rows,t.width=lines,rows,width
    return lines
end
return function(w,arg)
    local p,m=w.p,w.wm
    local tabs,t={},nil
    local cache=G.cache(131072)
    local active
    local function job(kind,run,done)
        assert(not w.busy,"Wait for the previous request")
        local token={kind=kind}
        active=token
        w:work(function() return run(token) end,function(...)
            active=nil
            if not token.cancel then done(...) end
        end)
    end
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
        tab.error,tab.lines=nil,nil
        local function fetch(token)
            local hit=mode~="reload" and cache:get(url)
            if hit then return hit end
            local data,head,base
            if localPath then data,head,base=D.fs.read(p,url),{},url
            else data,head,base=N.request(url,524288,nil,nil,token) end
            if token.cancel then return end
            local kind=(head["content-type"] or ""):lower()
            if kind:find("image/",1,true) or data:sub(1,4)=="\137PNG" then return {image={path=base,bytes=data}} end
            assert(#data<=262144,"Text page exceeds 256 KiB")
            assert(not data:find("%z"),"Binary file. Save it instead.")
            assert(kind=="" or kind:match("^text/") or kind:find("html") or kind:find("json") or kind:find("xml"),"Unsupported file. Use Save.")
            if #data>16384 then D.pause() if token.cancel then return end end
            local text,links,styles
            if kind:find("html") or data:find("<[Hh][Tt][Mm][Ll]") or base:match("%.html?$") then
                text,links,styles=document(data,base,kind)
            else text,links,styles=N.text(data,kind),{},{} end
            if token.cancel then return end
            return cache:put(url,{url=base,text=text,links=links,styles=styles},256+#url+#data+#text+128*#styles)
        end
        job("Loading",fetch,function(ok,r)
            if not ok then
                tab.error,tab.lines,tab.preview="Page unavailable. "..tostring(r):gsub("^.-:%d+: ",""),nil,nil
                tab.failed=url
                return
            end
            if r.image then m:open("viewer",r.image) return end
            if not mode then
                while #tab.history>tab.at do table.remove(tab.history) end
                tab.history[#tab.history+1]=r.url
                if #tab.history>32 then table.remove(tab.history,1) end
                tab.at=#tab.history
            elseif type(mode)=="number" then tab.at=mode end
            tab.lines,tab.preview,tab.styles,tab.failed=nil,nil,r.styles,nil
            tab.url,tab.text,tab.links,tab.scroll,tab.mark=r.url,r.text,r.links,0,nil
        end)
    end
    local function go() w:ask("Address",t.failed or t.url,function(url) loadPage(url) end) end
    local function history(step)
        local n=t.at+step
        if t.error and step==-1 then t.failed,t.error,t.lines=nil,nil,nil return end
        if t.history[n] then loadPage(t.history[n],n) end
    end
    local function follow(i)
        local link=assert(t.links[i],"Link not found")
        if not link.image then loadPage(link.url) return end
        local tab=t
        if tab.preview and tab.preview.n==i then m:open("viewer",tab.preview.file) return end
        job("Image",function(token)
            local bytes=N.request(link.url,524288,nil,nil,token)
            if token.cancel then return end
            local file={path=link.url,bytes=bytes}
            local ok,src=pcall(G.image,bytes)
            if not ok then return {file=file} end
            local cols=min(w.w-1,40)
            local s=G.createSurface(cols*2,12)
            s:fit(src,"fit",m.conf.filter)
            return {n=i,file=file,canvas=G.convert(s,cols,4,m.pal,{mono=m.mono})}
        end,function(ok,preview)
            if not ok then m:notify("Image unavailable") return end
            if not preview.canvas then m:open("viewer",preview.file) return end
            tab.preview,tab.lines=preview,nil
        end)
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
                assert(not D.fs.exists(p,path),"Destination exists")
                job("Saving",function(token) return N.request(url,524288,nil,nil,token) end,function(ok,bytes)
                    if not ok then m:notify("Download failed. Check connection or size.") return end
                    assert(not D.fs.exists(p,path),"Destination changed")
                    D.fs.write(p,path,bytes)
                    m:notify(#bytes.." bytes saved")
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
            elseif i==8 then loadPage(t.failed or t.url,"reload")
            elseif i==9 then t.zoom=t.zoom%3+1
            elseif i==10 then w:menu("History",t.history,function(j) loadPage(t.history[j],j) end)
            elseif i==11 then m.clip.text=t.url
            else cache=G.cache(131072) for _,v in ipairs(tabs) do v.preview,v.lines=nil,nil end end
        end)
    end
    local function draw(ui)
        local labels,selectedTab={},1
        for i,tab in ipairs(tabs) do
            labels[i]=i.." "..(tab.url:match("://([^/]+)") or "Page")
            if tab==t then selectedTab=i end
        end
        ui:tabs(1,labels,selectedTab,function(i) t=tabs[i] end)
        ui:bar(2,{{"<",function() history(-1) end},{">",function() history(1) end},{"Go",go},{"Menu",menu},
            {"Links",function() links() end},{"Save",function() links(true) end},{"Reload",function() loadPage(t.failed or t.url,"reload") end}})
        local address=t.failed or t.url
        local state=active and (active.cancel and "Stopping... " or active.kind.." [Esc] ") or ""
        if #address+#state>ui.w then address=address:sub(1,ui.w-#state-8).."..."..address:sub(-5) end
        ui:button(1,3,(state..address..(" "):rep(ui.w)):sub(1,ui.w),go)
        local width=max(12,ui.w-1-(t.zoom-1)*4)
        local lines=layout(t,width)
        if t.mark and (t.mark>#lines or t.last>#lines) then t.mark=nil end
        t.scroll=max(0,min(t.scroll,#lines-ui.h+3))
        for j=1,ui.h-3 do
            local i=t.scroll+j
            local s=lines[i] or ""
            local style=t.rows[i] or {}
            if style.photo then
                G.put(ui.buf,1,j+3,table.unpack(t.preview.canvas[style.photo]))
                ui:area(1,j+3,ui.w,1,function() follow(t.preview.n) end)
            else
                local selected=t.mark and i>=min(t.mark,t.last) and i<=max(t.mark,t.last)
                local paper=style.paper or "d"
                local ink=style.ink or (paper=="0" and "f" or "0")
                if ink==paper then ink=paper=="0" and "f" or "0" end
                ui:label(1,j+3,s,selected and "f" or ink,selected and "3" or paper)
                for pos,n,last in s:gmatch("()%[(%d+)[^%]]*%]()") do
                    local link=tonumber(n)
                    if not t.error and t.links[link] then
                        ui:label(pos,j+3,s:sub(pos,last-1),"9","f")
                        ui:area(pos,j+3,last-pos,1,function() follow(link) end)
                    end
                end
            end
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
            if k==keys.escape and active then active.cancel=true
            elseif k==keys.pageDown then t.scroll=t.scroll+w.h-4
            elseif k==keys.pageUp then t.scroll=t.scroll-w.h+4
            elseif k==keys.enter then go() elseif k==keys.tab then menu()
            elseif k==keys.up then t.scroll=t.scroll-1 elseif k==keys.down then t.scroll=t.scroll+1
            elseif k==keys.backspace then history(-1)
            elseif k==keys.c and mods.ctrl and t.mark then
                m.clip.text=table.concat(t.lines,"\n",min(t.mark,t.last),min(#t.lines,max(t.mark,t.last)))
            end
        end
    end}
end
