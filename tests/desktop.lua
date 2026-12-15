local H=dofile("tests/mocks.lua")
local disk=H.disk
local noop=function() end
os.date=os.date or function(s)
    if s=="!*t" then return {year=2026,month=12,day=14} end
    return "12:00"
end
local n=0
keys=setmetatable({},{__index=function(t,k) n=n+1 t[k]=n return n end})
local writes=0
term.current=function() return term end
term.getPaletteColor=function() return 1,1,1 end
term.setPaletteColor,term.setCursorPos,term.clear=noop,noop,noop
term.setTextColor,term.setBackgroundColor=noop,noop
term.blit=function(s,f,b) assert(#s==#f and #s==#b) writes=writes+#s end
H.input={"miko","es","sam","example1","example1","example2","example2","y"}
assert(loadfile("dist/dos-offline.lua"))()
H.input={"sam","example2","sudo apt update","example2","sudo apt install dos-desktop-full","example2","sudo craftos","example2"}
assert(loadfile("/startup.lua"))()
local D=assert(H.ctx)
assert(D.has("dos-desktop-full") and D.exit=="craftos",table.concat(H.printed,"\n"))
assert(D.fs.read(D.admin,"/usr/share/dpx.lua")==H.file("src/graphics/dpx.lua"))
assert(not fs.exists("/dos/usr/share/dpx.lua") and D.fs.exists(D.admin,"/usr/share/dpx.lua"))
assert(not pcall(D.fs.write,D.admin,"/usr/share/dpx.lua","edited"))
assert(not pcall(D.fs.remove,D.admin,"/usr/share/dpx.lua"))
assert(table.concat(D.fs.list(D.admin,"/usr/share")," "):find("dpx.lua",1,true))
assert(H.used()<380000)
H.report("PASS offline shared read-only modules and full desktop. Bytes",H.used())
D.exit=nil
local K=D.process
K.tasks,K.mail,K.timers,H.timers,H.events={},{},{},{},{}
local function flush()
    for i=1,300 do
        K.drain()
        local ready
        for timer,t in pairs(H.timers) do if t<=H.time then ready=timer break end end
        if ready then H.timers[ready]=nil K.dispatch("timer",ready)
        elseif #K.mail==0 then return end
    end
    error("Unbounded work")
end
local function dispatch(...) K.dispatch(...) flush() end
local function key(k) dispatch("key",keys[k]) end
local function start(cmd)
    local p=K.spawn(D.admin,"desktop test",function(t)
        D.users.session(t,D.users.users.sam)
        H.out,H.code=D.exec(t,cmd)
    end,true)
    flush()
    return assert(D.desktop,H.out or ("Desktop failed "..p.state)),p
end
local m,p=start("startx")
assert(m.w==51 and m.h==19 and writes>=969 and #m.windows==0)
local function healthy(w)
    assert(w and w.app and w.ui and not w.crash,w and (w.crash or w.name) or "No window")
    return w
end
local function open(name,arg)
    local w=m:open(name,arg)
    flush()
    return healthy(w)
end
local function send(w,...) w:send(...) flush() healthy(w) end
local function click(w,x,y) send(w,"mouse_click",1,x,y) end
local function choose(w,i)
    assert(w.modal and w.modal.items and w.modal.items[i],w.name.." missing menu "..tostring(i))
    for _=2,i do send(w,"key",keys.down) end
    send(w,"key",keys.enter)
end
local function paste(w,s)
    send(w,"paste",s)
    send(w,"key",keys.enter)
end
local function contents(w)
    local a={}
    for i=1,w.h do a[i]=w.ui.buf[i][1] end
    return table.concat(a,"\n")
end
key("f1") assert(m.menu and #m.menu.items>=20)
key("enter")
local terminal=healthy(m:active())
dispatch("paste","echo DSH > work") key("enter")
assert(disk["dos/home/sam/work"]=="DSH\n",contents(terminal))
dispatch("mouse_click",1,terminal.x+1,terminal.y)
dispatch("mouse_drag",1,4,4) dispatch("mouse_up",1,4,4)
assert(terminal.x==3 and terminal.y==4)
dispatch("mouse_click",1,terminal.x+terminal.w-1,terminal.y+terminal.h)
dispatch("mouse_drag",1,36,12) dispatch("mouse_up",1,36,12)
assert(terminal.w==34 and terminal.h==8)
key("f9") assert(terminal.restore) key("f9") assert(not terminal.restore)
key("f8") assert(terminal.hidden) m:focus(terminal)
key("f3") local files=healthy(m:active()) assert(files.name=="files")
key("f4") local editor=healthy(m:active())
dispatch("paste","print(42)") click(editor,6,1)
assert(editor.modal) paste(editor,"work.lua")
assert(disk["dos/home/sam/work.lua"]=="print(42)",contents(editor))
key("f7") assert(terminal.w<51)
key("f6") assert(m.space==2) m:workspace(1) flush()
m:close(files,true) m:close(editor,true) flush()
H.report("PASS startx, launcher, terminal, mouse move/resize, minimize, maximize, tiling, Files and Editor save")
local app=open("software")
click(app,6,1) paste(app,"hello")
click(app,2,2) choose(app,3) choose(app,2)
assert(app.modal.field.secret)
paste(app,"example2")
assert(D.has("hello"),contents(app))
m:close(app,true)
for _,name in ipairs({"settings","tasks","devices","perf","log","users","network","mixer","media","clock","calendar","calc","help"}) do
    local w=open(name)
    m:close(w,true)
end
for _,name in ipairs({"studio","sky"}) do
    D.fs.write(p,name..".lua",H.file("sdk/desktop/"..name..".lua"))
    paste(terminal,"lua "..name..".lua")
end
local studio=healthy(m:active())
assert(studio.custom,contents(terminal))
click(studio,18,1)
assert(m.clip.text and m.clip.text:find("volume",1,true))
assert(m.conf.walls[1]=="/home/sam/sky.ppm",contents(terminal))
local viewer=open("viewer","sky.ppm")
assert(contents(viewer):find("128x72",1,true))
m:close(viewer,true) m:close(studio,true)
m.apps.broken={title="Oops",create=function() error("Intentional failure") end}
local bad=m:open("broken") flush()
assert(bad.crash and D.desktop==m)
m:close(bad,true)
H.report("PASS graphical APT, tools, SDK application, clipboard, wallpaper, PPM viewer and window failure isolation")
local samples
local speaker={playAudio=function(data) samples=data return true end,stop=noop}
peripheral.getNames=function() return {"left"} end
peripheral.getType=function(side) if side=="left" then return "speaker" end end
peripheral.wrap=function(side) if side=="left" then return speaker end end
D.fs.write(p,"chord.pcm",string.char(1,255,127,128):rep(300))
local media=open("media","chord.pcm")
assert(samples and #samples==1200 and samples[3]==127 and samples[4]==-128)
click(media,6,media.h)
assert(D.audio.volume==0)
paste(terminal,"audio volume 50")
assert(D.audio.volume==50)
paste(terminal,"echo playback > progress")
assert(disk["dos/home/sam/progress"]=="playback\n")
dispatch("speaker_audio_empty","left")
assert(not D.audio.playing)
m:close(media,true)
paste(terminal,"dpx")
assert(contents(terminal):find("102x57",1,true),contents(terminal))
if romText then
    D.fs.write(p,"studio.dospkg",H.file("dist/studio.dospkg"))
    D.commands.dpkg.fn(D.admin,{"-i","/home/sam/studio.dospkg"})
    assert(D.has("studio"))
    paste(terminal,"studio")
    local installed=healthy(m:active())
    assert(installed.custom,contents(terminal))
    m:close(installed,true)
end
local pages=0
local cdnFetches=0
local posts=0
local cdn="https://cdn.discordapp.com/attachments/1/2/sky.ppm"
local api={
    ["/users/@me"]='{"id":"77","username":"example","bot":true}',
    ["/users/@me/guilds?limit=100"]='[{"id":"10","name":"Test"}]',
    ["/guilds/10"]='{"id":"10","roles":[{"id":"10","permissions":"68608"}]}',
    ["/guilds/10/members/77"]='{"roles":[]}',
    ["/guilds/10/channels"]='[{"id":"11","type":0,"name":"news"},{"id":"12","type":0,"name":"private","permission_overwrites":[{"type":1,"id":"77","deny":"1024","allow":"0"}]}]',
    ["/channels/11/messages?limit=20"]='[{"id":"43","author":{"username":"A"},"content":"Testing","attachments":[{"filename":"sky.ppm","url":"'..cdn..'"}]}]'
}
local secret="fixture.only"
local rate=false
local pending=false
local function request(o)
    if o.url==cdn then
        assert(not o.headers.Authorization)
        cdnFetches=cdnFetches+1
        return H.response(disk["dos/home/sam/sky.ppm"],200,{["Content-Type"]="image/x-portable-pixmap"})
    end
    if o.url=="https://web.test/" then
        pages=pages+1
        return H.response('<html><h1>News</h1><script>unsafe</script><p style="color:red">Text</p><a href="/next">Follow</a><img src="'..cdn..'"></html>',200,{["Content-Type"]="text/html"})
    end
    if o.url=="https://web.test/next" then return H.response("Second page") end
    local path=assert(o.url:match("^https://discord%.com/api/v10(.*)"))
    assert(o.headers.Authorization=="Bot "..secret and not o.redirect)
    if rate then return nil,"retry",H.response('{"retry_after":20}',429) end
    if path=="/channels/11/messages" then
        assert(o.method=="POST" and o.body:find('"parse":[]',1,true) and o.body:find("message",1,true))
        posts=posts+1
        return H.response('{"id":"44","author":{"username":"example","bot":true},"content":"message"}')
    end
    if pending then os.pullEvent("reply_ready") end
    return H.response((assert(api[path],path)))
end
http={get=request,post=request}
local browser=open("browser","https://web.test/")
assert(contents(browser):find("News",1,true) and not contents(browser):find("unsafe",1,true),contents(browser))
send(browser,"key",keys.tab) choose(browser,3) choose(browser,1)
assert(contents(browser):find("Second page",1,true),contents(browser))
send(browser,"key",keys.backspace)
assert(pages==1 and contents(browser):find("News",1,true))
send(browser,"key",keys.tab) choose(browser,4) choose(browser,3)
assert(browser.modal.field.value=="sky.ppm",browser.modal.field.value)
send(browser,"key",keys.a,nil,nil,false,{ctrl=true})
paste(browser,"copy.ppm")
assert(disk["dos/home/sam/copy.ppm"]==disk["dos/home/sam/sky.ppm"])
m:close(browser,true)
local originalCount=cdnFetches
browser=open("browser",cdn)
local photo=healthy(m:active())
assert(photo.name=="viewer" and cdnFetches==originalCount+1)
send(photo,"mouse_scroll",-1)
local center=contents(photo)
assert(center:find("2x / arrows",1,true))
send(photo,"key",keys.down)
assert(contents(photo)~=center)
send(photo,"key",keys.home)
click(photo,10,1)
send(photo,"key",keys.a,nil,nil,false,{ctrl=true})
paste(photo,"original.ppm")
assert(cdnFetches==originalCount+1 and disk["dos/home/sam/original.ppm"]==disk["dos/home/sam/sky.ppm"])
m:close(photo,true) m:close(browser,true)
local discord=open("discord")
local function menu(i) send(discord,"key",keys.tab) choose(discord,i) end
menu(1)
assert(discord.modal.field.secret)
send(discord,"paste",secret)
assert(not contents(discord):find(secret,1,true))
send(discord,"key",keys.enter)
choose(discord,1)
menu(3)
assert(#discord.modal.items==1 and discord.modal.items[1]=="news")
pending=true choose(discord,1)
assert(discord.busy)
send(discord,"paste","message")
assert(contents(discord):find("message",1,true))
pending=false dispatch("reply_ready")
assert(contents(discord):find("Testing",1,true) and posts==0,contents(discord))
menu(7) choose(discord,5) choose(discord,1)
local image=healthy(m:active())
assert(image.name=="viewer" and contents(image):find("128x72",1,true))
m:close(image,true)
send(discord,"key",keys.enter) choose(discord,1) assert(posts==0)
send(discord,"key",keys.enter) assert(posts==0)
choose(discord,2) assert(posts==1 and contents(discord):find("[bot]",1,true),contents(discord))
assert(m.notifications[#m.notifications].text:find("#news",1,true))
assert(D.audio.channels.notify and D.audio.waiting)
dispatch("speaker_audio_empty","left")
rate=true menu(5) assert(contents(discord):find("Rate limited",1,true),contents(discord))
rate=false menu(5) assert(contents(discord):find("Cooling down",1,true))
m:close(discord,true)
for _,v in pairs(disk) do assert(type(v)~="string" or not v:find(secret,1,true)) end
H.report("PASS browser layout, history, cache, image download and mock Discord channel ACL, async reads, consent, CDN viewer, notifications, throttling and token lifetime")
key("f12")
assert(not D.desktop and H.code==0,H.out)
assert(D.preferences(p).walls[1]=="/home/sam/sky.ppm")
m,p=start("startdde")
assert(healthy(m:active()).name=="terminal")
key("f12")
local scale=1
term.setTextScale=function(n) scale=n end
term.getTextScale=function() return scale end
peripheral.wrap=function(name) if name=="right" then return term end end
peripheral.getType=function(name) if name=="right" then return "monitor" end end
m,p=start("dde --monitor right")
assert(scale==.5 and m.side=="right")
dispatch("monitor_touch","right",2,1) assert(m.menu)
dispatch("peripheral_detach","right")
assert(not D.desktop and scale==1)
m,p=start("dde --safe-mode")
assert(#m.windows==0 and m.safe)
key("f12")
H.report("PASS DSH return, saved session, monitor touch, display removal, scale restoration and safe mode")
