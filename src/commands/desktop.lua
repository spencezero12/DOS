local D=...
local V=D.fs
local defaults={theme="night",mode="native",fit="fill",profile="Performance",filter="nearest",dither="none",fps=30,autostart=false,
    restore=true,sound=true,panel=true,icons=true,monitor="",rotate=false,double=400,menuKey="f1",terminalKey="f2"}
local profiles={
    Performance={"native","nearest","none",30},
    Balanced={"native","area","none",20},
    Quality={"high","area","ordered",15}
}
function D.setProfile(c,name)
    local v=profiles[name]
    c.profile=v and name or "Custom"
    if v then
        c.mode,c.filter,c.dither,c.fps=table.unpack(v)
        if name=="Performance" then c.rotate=false end
    end
end
function D.preferences(p,reset)
    local path=p.u.home.."/.dde"
    local out=D.copy(defaults)
    out.walls={"dusk","tide","plum"}
    out.session={}
    out.assoc={}
    out.palette={}
    if not reset and V.exists(p,path) then
        local ok,conf=pcall(function() return textutils.unserialize(V.read(p,path)) end)
        if ok and type(conf)=="table" then
            for k,v in pairs(defaults) do if type(conf[k])==type(v) then out[k]=conf[k] end end
            -- Keep existing installations' tuning, including the old 15 Hz cap.
            if not profiles[conf.profile] then out.profile="Custom" end
            if type(conf.walls)=="table" then
                for i=1,3 do if type(conf.walls[i])=="string" then out.walls[i]=conf.walls[i] end end
            end
            if type(conf.palette)=="table" then
                for slot,color in pairs(conf.palette) do
                    if type(slot)=="number" and slot>=1 and slot<=16 and slot%1==0 and type(color)=="number"
                        and color>=0 and color<=0xffffff and color%1==0 then out.palette[slot]=color end
                end
            end
            if type(conf.assoc)=="table" then
                for ext,app in pairs(conf.assoc) do
                    if type(ext)=="string" and type(app)=="string" then out.assoc[ext]=app end
                end
            end
            if type(conf.session)=="table" then
                for i=1,math.min(8,#conf.session) do
                    local v=conf.session[i]
                    if type(v)=="table" and type(v.name)=="string" and type(v.x)=="number" and type(v.y)=="number"
                        and type(v.w)=="number" and type(v.h)=="number" and type(v.space)=="number" and v.space>=1 and v.space<=3 then
                        out.session[#out.session+1]=v
                    end
                end
            end
        end
    end
    if not ({[10]=true,[15]=true,[20]=true,[30]=true,[60]=true})[out.fps] then out.fps=15 end
    if not ({native=true,low=true,standard=true,high=true,extended=true,ultra=true})[out.mode] then out.mode="native" end
    out.double=math.min(900,math.max(150,out.double))
    return out
end
function D.savePreferences(p,conf)
    V.write(p,p.u.home.."/.dde",textutils.serialize(conf,{compact=true}))
end
local function launch(p,a)
    local safe=a[1]=="--safe-mode"
    if a[1]=="--reset-config" then
        if V.exists(p,p.u.home.."/.dde") then
            write("Reset desktop preferences? [y/N] ")
            if read():lower()~="y" then return "Cancelled\n" end
        end
        D.savePreferences(p,D.preferences(p,true))
        return "Defaults restored\n"
    end
    local conf=D.preferences(p,safe)
    if a[1]=="--autostart" then
        assert(a[2]=="on" or a[2]=="off","Use dde --autostart on|off")
        conf.autostart=a[2]=="on"
        D.savePreferences(p,conf)
        return
    end
    assert(not D.desktop,"Desktop already running")
    assert(not a[1] or safe or (a[1]=="--monitor" and a[2]),"Use dde --help")
    if not D.has("dde-core") then return "Run sudo apt update, then sudo apt install dos-desktop-full\n",1 end
    local side=a[2] or conf.monitor
    if safe then conf.restore,conf.icons,conf.walls=false,false,{"#191820","#191820","#191820"} end
    return D.ext("dde-core").run(p,conf,side~="" and side or nil,safe)
end
D.cmd("startx startdde dde","[--safe-mode|--monitor SIDE|--reset-config|--autostart on/off]",
    "Start the optional desktop. F1 menu, F12 return to DSH.",launch,0,2,true)
function D.autostart(p)
    if D.has("dde-core") and D.preferences(p).autostart then launch(p,{}) end
end
D.cmd("audio","devices|status|play FILE|queue FILE|stop|pause|resume|volume N|mute|unmute|device NAME|test",
    "Control the optional DAS speaker server.",function(p,a) return D.ext("das").command(p,a) end,1,2)
D.cmd("dpx","[MONITOR|calibrate]","Show dimensions or check pointer mapping in DSH. Q exits.",function(p,a)
    if a[1]=="calibrate" then
        if p.pid~=D.process.focus or D.desktop then return "Press F12 and run dpx calibrate in DSH.\n",1 end
        local g,mode=D.ext("dpx"),D.preferences(p).mode
        D.tui.frame(function()
            local x,y=1,1
            while true do
                local r=g.resolution(term,mode)
                local point=g.point(r,x,y)
                term.clear()
                D.tui.row(1,("DPX %dx%d | click corners | Q exits"):format(r.cols,r.lines),true)
                if point then
                    D.tui.row(2,("Cell %d,%d  2x3 starts %d,%d"):format(x,y,point.sx,point.sy))
                    D.tui.row(3,("Virtual center %d,%d (%dx%d)"):format(point.vx,point.vy,r.virtualWidth,r.virtualHeight))
                    term.setCursorPos(x,y) term.write("+")
                end
                local e,k,u,v=os.pullEvent()
                if e=="key" and k==keys.q then break end
                if e=="mouse_click" or e=="mouse_drag" then x,y=u,v end
            end
        end)
        return
    end
    local t=a[1] and peripheral.wrap(a[1]) or term
    local s=D.ext("dpx").resolution(t,D.preferences(p).mode)
    return ("%dx%d cells | %dx%d positions | %dx%d virtual\n"):format(s.cols,s.lines,s.width,s.height,s.virtualWidth,s.virtualHeight)
end,0,1)
