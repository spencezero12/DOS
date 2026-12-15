local D=...
local A,G=D.ext("das"),D.ext("dpx")
return function(w,arg)
    local p=w.p
    A.start(p)
    local list,index,repeatMode,shuffle={},0,false,false
    local function cmd(op,v) return A.command(p,{op,v}) end
    local function play(i,queue)
        local path=assert(list[i],"Empty playlist")
        cmd(queue and "queue" or "play",path)
        if not queue then index=i end
    end
    local function add(path)
        list[#list+1]=path
        play(#list)
    end
    local function skip()
        if #list>0 then play(shuffle and math.random(#list) or (index%#list+1)) end
    end
    local function library()
        local choices={"Open file","Open URL","Scan folder","Playlist","Queue item","Repeat","Shuffle","Show cover","Select Speaker","Mute"}
        w:menu("Media",choices,function(i)
            if i==1 then w:picker(".",add)
            elseif i==2 then w:ask("Audio URL","https://",add)
            elseif i==3 then
                w:ask("Music folder",p.cwd,function(path)
                    list={}
                    for _,name in ipairs(D.fs.list(p,path)) do
                        local ext=name:lower():match("%.(%w+)$")
                        if ext=="dfpwm" or ext=="pcm" or ext=="wav" then list[#list+1]=D.fs.resolve(p,path.."/"..name) end
                    end
                    assert(#list>0,"No music found")
                    play(1)
                end)
            elseif i==4 or i==5 then
                local labels={}
                for j,path in ipairs(list) do labels[j]=path:gsub("[?#].*$",""):match("[^/]+$") end
                w:menu("Playlist",labels,function(j) play(j,i==5) end)
            elseif i==6 then repeatMode=not repeatMode
            elseif i==7 then shuffle=not shuffle
            elseif i==8 then
                local s=assert(A.channels.music,"No track")
                assert(not s.path:match("^https?://"),"Choose local cover.png")
                w.wm:open("viewer",D.fs.parent(D.fs.resolve(p,s.path)).."/cover.png")
            elseif i==9 then
                local names=A.devices()
                w:menu("Output",names,function(j) cmd("device",names[j]) end)
            elseif i==10 then cmd(A.muted and "unmute" or "mute") end
        end)
    end
    if arg then add(arg) end
    local function draw(ui)
        ui:bar(1,{{"Menu",library},{A.paused and "Play" or "Pause",function() cmd(A.paused and "resume" or "pause") end},
            {"Stop",function() index=0 cmd("stop") end},{"Next",skip},{"Mute",function() cmd(A.muted and "unmute" or "mute") end}})
        local song=A.channels.music
        ui:label(1,2,(song and song.name or A.lastError or "Open file / URL")..(repeatMode and " R" or "")..(shuffle and " S" or ""),"9")
        if song then
            ui:label(1,3,("%s %.1f / %.1f s"):format(song.format,song.pos/48000,song.total/48000))
            ui:progress(1,4,ui.w,song.pos/song.total)
        end
        local y=ui.h
        ui:label(1,y,A.muted and "Mute" or ("V"..A.volume))
        ui:progress(6,y,ui.w-5,A.volume/100,function(x) cmd("volume",tostring(math.floor(x*100+.5))) end)
        if ui.h>6 then
            local plot=G.createSurface(ui.w*2,(ui.h-5)*3,0x191820)
            local width=math.max(1,math.floor(plot.w/16))
            for i,v in ipairs(A.spectrum) do
                local height=math.floor(v^.5*plot.h)
                plot:fillRect(1+(i-1)*width,plot.h-height+1,width-1,height,0x9278b5)
            end
            for i=2,#A.wave do
                local function point(j) return 1+(j-1)*(plot.w-1)/47,1+(A.wave[j]+128)*(plot.h-1)/255 end
                local x1,y1=point(i-1)
                local x2,y2=point(i)
                plot:drawLine(x1,y1,x2,y2,0x71c7ca)
            end
            G.overlay(ui.buf,G.convert(plot,ui.w,ui.h-5,w.wm.pal,{mono=w.wm.mono}),1,5)
        end
    end
    return {draw=draw,live=true,tick=function()
        if not A.playing and not A.lastError and index>0 and not A.paused then
            if repeatMode then play(index) elseif index<#list or shuffle then skip() else index=0 end
        end
    end,event=function(e,k)
        if e=="mouse_scroll" then cmd("volume",tostring(math.max(0,math.min(100,A.volume-k*5)))) end
    end}
end
