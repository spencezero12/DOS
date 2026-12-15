return function(H,D,p,run)
    local function noop() end
    local events,output={},{}
    local function event(key) events[#events+1]={"key",keys[key]} end
    local pull=os.pullEvent
    os.pullEvent=function(filter)
        local e=assert(table.remove(events,1),"Unexpected UI wait")
        assert(not filter or filter==e[1])
        return table.unpack(e)
    end
    keys={q=1,enter=2,f2=3,f3=4,down=5,up=6,backspace=7,pageDown=8,pageUp=9}
    local cursor=1
    local w,h=26,10
    term.getSize=function() return w,h end
    term.current=function() return term end
    term.redirect=noop
    term.clear=noop
    term.setBackgroundColor=noop
    term.setTextColor=noop
    term.setCursorPos=function(x,y) assert(x>=1 and y>=1 and x<=w and y<=h) cursor=y end
    term.write=function(s) assert(#s<=w) output[#output+1]=s end
    local colorsSet={}
    term.getPaletteColor=function(c) return c/65536,0,0 end
    term.setPaletteColor=function(c,r,g,b) colorsSet[c]={r,g,b} end
    local drawn=0
    term.blit=function(txt,fg,bg)
        assert(#txt==w and #fg==w and #bg==w and cursor>=1)
        drawn=drawn+1
    end
    event("q")
    run("image https://test/tiny",nil,1)
    http.get=function() return H.response(H.file("dist/test1.png"),200,{["Content-Type"]="image/png"}) end
    run("image https://test/tiny")
    assert(drawn==h and colorsSet[1][1]==1/65536)
    term.isColor=function() return false end
    event("q")
    run("image https://test/tiny")
    assert(drawn==2*h)
    term.isColor=function() return true end
    local n=0
    http.get=function(opts)
        n=n+1
        if opts.url=="https://test/" then return H.response('<html><a href="/second">Visit</a></html>') end
        assert(opts.url=="https://test/second")
        return H.response("Second page")
    end
    H.input={"1"}
    event("enter") event("q") event("q")
    run("browser https://test/")
    assert(n==3 and table.concat(output):find("Second page",1,true))
    H.input={"example.bot.only"}
    http.get=function(opts)
        assert(opts.url=="https://discord.com/api/v10/channels/123/messages?limit=10" and not opts.redirect)
        assert(opts.headers.Authorization=="Bot example.bot.only")
        return H.response('[{"author":{"username":"Test"},"content":"hello"}]')
    end
    event("q")
    run("discord read 123")
    assert(table.concat(output):find("Test> hello",1,true))
    H.input={"example.bot.only"}
    http.get=function() return H.response("",302,{Location="https://test/"}) end
    assert(not run("discord read 123",nil,1):find("example.bot.only",1,true))
    events[#events+1]={"char","a"}
    event("enter")
    events[#events+1]={"paste","two"}
    event("f2") event("f3")
    run("nano scratch")
    run("cat scratch","a\ntwo\n")
    for _,cmd in ipairs({"fm","more scratch","less scratch","top","logview","dosconfig"}) do event("q") run(cmd) end
    assert(#events==0)
    os.pullEvent=pull
    run("calc '(3+2)*4'","20\n")
    D.fs.write(p,"hello.lua","print(dos.users.name, dos.config.get('HOSTNAME'))")
    run("lua hello.lua","root\tmiko\n")
    D.fs.write(p,"pixels.lua",H.file("examples/pixels.lua"))
    run("lua pixels.lua")
    local pw,ph=D.image.decode(D.fs.read(p,"pixels.ppm"))
    assert(pw==w*2 and ph==h*3)
    H.report("PASS compact UI, palette restore, mono, browser history, bot read, editor, pager and SDK")
end
