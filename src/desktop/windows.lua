-- DOS Window Manager. The dispatcher owns input, workers own local buffers.
local D=...
local G,T,K=D.ext("dpx"),D.ext("dgtk"),D.process
local M,W={},{}
M.__index=M
W.__index=W
local min,max,floor=math.min,math.max,math.floor
local function bound(n,a,b) return min(b,max(a,n)) end
local function index(t,v) for i,x in ipairs(t) do if v==x then return i end end end
function M.new(owner,device,conf)
    local w,h=device.getSize()
    assert(w>=22 and h>=10,"DDE needs at least 22x10 cells")
    return setmetatable({p=owner,target=device,conf=conf,w=w,h=h,space=1,windows={},clip={},mods={},
        output=G.output(device),dirty=true,notifications={},alive=true,workers={},apps={},serial=0},M)
end
function M:wake()
    self.slide=nil
    self.dirty=true
    if self.alive and not self.pending and K.tasks[self.p.pid] then
        self.pending=true
        K.post(self.p.pid,"dde_redraw")
    end
end
function M:notify(s,sound)
    local q=self.notifications
    q[#q+1]={text=tostring(s):gsub("%c"," "):sub(1,150),untilTime=os.clock()+4}
    if #q>8 then table.remove(q,1) end
    if sound and D.audio and self.conf.sound then pcall(D.audio.chime) end
    self:wake()
end
function M:active()
    for i=#self.windows,1,-1 do
        local w=self.windows[i]
        if not w.hidden and w.space==self.space then return w end
    end
end
function M:focus(w)
    local i=index(self.windows,w)
    if not i or self:active()==w then return end
    table.remove(self.windows,i)
    self.windows[#self.windows+1]=w
    self.space,w.hidden=w.space,false
    if w.deferred then w:refresh() end
    self:wake()
end
function M:cycle()
    for _,w in ipairs(self.windows) do if w.space==self.space and not w.hidden then self:focus(w) return end end
end
function W:send(...)
    if self.task and K.tasks[self.task.pid] and #K.mail<180 then K.post(self.task.pid,"ui",...) end
end
function W:work(fn,complete)
    assert(not self.busy,"Request in progress")
    self.busy=true
    self.job=K.spawn(self.p,"io/"..self.name,function()
        local result=table.pack(pcall(fn))
        if not self.closed then
            self:send("done",complete,result)
        end
    end)
end
function W:refresh() self:send("refresh") end
function W:ask(label,initial,accept,secret) T.dialog(self,label,initial,accept,secret) end
function W:menu(label,items,accept) T.menu(self,label,items,accept) end
function W:confirm(label,accept)
    self:menu(label,{"Cancel","Confirm"},function(i) if i==2 then accept() end end)
end
function W:admin(action)
    local p=self.p
    if p.u.uid==0 then action(p) return end
    assert(D.users.sudo[p.u.name],"Administrator required")
    self:ask("sudo / Password","",function(secret)
        assert(D.users.verify(p.u.name,secret),"Authentication failed")
        local elevated=D.copy(p)
        elevated.u=D.root
        action(elevated)
    end,true)
end
function W:picker(path,accept)
    local dir=D.fs.resolve(self.p,path or ".")
    local files=D.fs.list(self.p,dir)
    table.insert(files,1,"..")
    self:menu(dir,files,function(i)
        local target=D.fs.stat(self.p,dir.."/"..files[i])
        if target.dir then self:picker(target.path,accept) else accept(target.path) end
    end)
end
function W:close() self.wm:close(self,true) end
function W:geometry(x,y,width,height)
    local m=self.wm
    self.w=bound(floor(width),min(20,m.w),m.w)
    self.h=bound(floor(height),5,m.h-3)
    self.x=bound(floor(x),1,m.w-self.w+1)
    self.y=bound(floor(y),2,m.h-1-self.h)
    self:refresh()
    m:wake()
end
function W:expand(full)
    local m=self.wm
    if self.restore then
        local r=self.restore
        self.restore,self.full=nil,nil
        self:geometry(table.unpack(r))
    else
        self.restore={self.x,self.y,self.w,self.h}
        self.full=full
        self:geometry(1,2,m.w,m.h-3)
        if full then self.y,self.h=1,m.h-1 end
    end
end
function M:tile()
    local list={}
    for _,w in ipairs(self.windows) do if w.space==self.space and not w.hidden then list[#list+1]=w end end
    if #list==0 then return end
    local cols=min(max(1,floor(self.w/20)),math.ceil(math.sqrt(#list)))
    local rects=T.layout("grid",1,2,self.w,self.h-2,#list,cols)
    for i,w in ipairs(list) do
        local r=rects[i]
        w.restore,w.full=nil,nil
        w:geometry(r[1],r[2],r[3],r[4]-1)
    end
end
function M:close(w,force)
    local i=index(self.windows,w)
    if not i then return end
    if not force and w.app and w.app.beforeClose and not w.crash then w:send("close") return end
    if w.job and K.tasks[w.job.pid] then pcall(K.signal,D.admin,w.job.pid,"TERM") end
    if w.app and w.app.dispose then pcall(w.app.dispose) end
    if w.task and K.tasks[w.task.pid] and w.task~=K.current then pcall(K.signal,D.admin,w.task.pid,"TERM") end
    if w.task then
        for id in pairs(w.task.jobs or {}) do if K.tasks[id] then pcall(K.signal,D.admin,id,"TERM") end end
    end
    if self.drag and self.drag.w==w then self.drag=nil end
    if self.capture==w then self.capture=nil end
    w.closed=true
    table.remove(self.windows,i)
    self:wake()
end
function W:draw()
    local ui=T.new(self.w,self.h)
    if self.crash then
        ui:label(1,1,"Application stopped","6")
        ui:label(1,2,self.crash)
        ui:button(1,4," Close ",function() self:close() end)
    else
        self.app.draw(ui)
        if self.modal then T.drawDialog(self,ui) end
    end
    self.ui,self.deferred=ui,nil
    self.wm:wake()
end
function W:event(e,k,x,y,twice,mods)
    if e=="done" then self.busy=false k(table.unpack(x,1,x.n))
    elseif e=="close" then
        if self.app.beforeClose then self.app.beforeClose() else self:close() end
    elseif e=="pulse" then
        if self.app.tick then return self.app.tick() end
    elseif e~="refresh" and not T.handle(self,e,k,x,y,twice,mods or {}) and self.app.event then
        self.app.event(e,k,x,y,twice,mods or {})
    end
end
function M:open(name,arg,place)
    assert(#self.windows<12,"Window limit (12)")
    local spec=assert(self.apps[name],"Unknown application")
    if spec.pkg and not D.has(spec.pkg) then self:notify("Install "..spec.pkg.." with APT") return end
    self.serial=self.serial+1
    local offset=(self.serial-1)%4
    local w=setmetatable({name=name,title=spec.title,wm=self,space=self.space,id=self.serial},W)
    w:geometry(2+offset*2,3+offset,min(self.w-2,spec.width or 48),min(self.h-5,spec.height or 16))
    if place then
        w:geometry(place.x,place.y,place.w,place.h)
        w.space,w.hidden=place.space,place.hidden
    end
    self.windows[#self.windows+1]=w
    w.task=K.spawn(self.p,"dde/"..name,function(t)
        t.alias,t.functions,t.jobs,t.history=D.copy(self.p.alias or {}),D.copy(self.p.functions or {}),{},{}
        w.p=t
        local ok,why=pcall(function()
            local factory=spec.create or D.ext(spec.pkg)
            w.app=assert(factory(w,arg))
            w:draw()
            while self.alive and not w.closed do
                local event=table.pack(os.pullEvent("ui"))
                local success,msg=pcall(w.event,w,table.unpack(event,2,event.n))
                if not success then w.modal=nil self:notify(msg) end
                if not w.closed and msg~=false then
                    if w.hidden or w.space~=self.space then w.deferred=true
                    elseif not (event[2]=="pulse" and w.name=="editor") then w:draw() end
                end
            end
        end)
        if not ok then
            w.crash=tostring(why)
            D.log("DDE window failed: "..name)
            w:draw()
        end
        return ok and 0 or 1
    end)
    self:wake()
    return w
end
function M:resetPointer()
    self.drag,self.capture,self.clickTarget,self.x,self.y=nil,nil,nil,nil,nil
    self.coords=G.resolution(self.target,self.conf.mode)
end
local function move(m,d,x,y)
    local w=d.w
    if w.restore or w.hidden or w~=m:active() then m.drag=nil return end
    if d.kind=="move" then
        local left=bound(x-d.dx,1,m.w-w.w+1)
        local top=bound(y-d.dy,2,m.h-w.h-1)
        if w.x~=left or w.y~=top then
            w.x,w.y=left,top
            m.dirty,m.motion=true,true
        end
    else
        -- Anchor the top left. Resizing past an edge must not move the window.
        local width=bound(x-w.x+1,20,m.w-w.x+1)
        local height=bound(y-w.y,5,m.h-w.y-1)
        if width~=w.w or height~=w.h then
            w.w,w.h=width,height
            m.dirty,m.motion,m.resize=true,true,w
        end
    end
end
function M:pointer(e,button,x,y,twice)
    local d=self.drag
    if d and (e=="mouse_up" or e=="mouse_drag") then
        if button~=d.button then return true end
        move(self,d,x,y)
        if e=="mouse_up" then
            if not self.drag then return true end
            self.drag=nil
            if d.kind=="move" and (x==1 or x==self.w) and self.w>=40 then
                local split=floor(self.w/2)
                d.w:geometry(x==1 and 1 or split+1,2,x==1 and split or self.w-split,self.h-3)
            end
        end
        return true
    end
    if self.capture and (e=="mouse_drag" or e=="mouse_up") then
        local w=self.capture
        if e=="mouse_up" then self.capture=nil end
        w:send(e,button,bound(x-w.x+1,1,w.w),bound(y-w.y,1,w.h),false,D.copy(self.mods))
        return true
    end
    if e=="mouse_click" then self.capture,self.drag=nil,nil end
    for i=#self.windows,1,-1 do
        local w=self.windows[i]
        local pos=G.point(self.coords,x,y,w)
        if not pos then return true end
        local u,v=pos.u,pos.v
        if w.space==self.space and not w.hidden and u>=1 and u<=w.w and v>=0 and v<=w.h then
            if e=="mouse_click" then
                twice=twice and self.clickTarget==w and self.clickButton==button
                self.clickTarget,self.clickButton=w,button
                self:focus(w)
                if v==0 then
                    if button==2 then self:windowMenu(w)
                    elseif u>=w.w-1 then self:close(w)
                    elseif u>=w.w-3 then w:expand(false)
                    elseif u>=w.w-5 then w.hidden=true self:wake()
                    elseif twice then w:expand(false)
                    elseif not w.restore and button==1 then
                        self.drag={kind="move",w=w,dx=x-w.x,dy=y-w.y,button=button}
                    end
                    return true
                elseif u==w.w and v==w.h and not w.restore and button==1 then
                    self.drag={kind="resize",w=w,button=button}
                    return true
                end
                self.capture=w
            end
            if w.crash then if e=="mouse_click" then self:close(w,true) end
            else w:send(e,button,u,v,twice,D.copy(self.mods)) end
            return true
        end
    end
    if e=="mouse_click" then self.clickTarget=nil end
end
-- Cache one window as complete immutable text/ink rows, including its chrome.
-- Movement only splices those rows onto the previous underlying layer.
local function stamp(a,x,y,rows)
    local left=x-1
    for j=1,#rows do
        local at=y+j-1
        local src,dst=rows[j],a[at]
        if dst then
            local suffix=x+#src[1]
            for k=1,3 do dst[k]=dst[k]:sub(1,left)..src[k]..dst[k]:sub(suffix) end
        end
    end
end
local function layer(w,focused)
    local cached=w.layer
    if cached and cached.ui==w.ui and cached.active==focused and cached.title==w.title
        and cached.w==w.w and cached.h==w.h and cached.full==w.full then return cached end
    local a=G.canvas(w.w,w.h+1,"d")
    local title=(" "..w.title..(" "):rep(w.w)):sub(1,w.w-6).." - + x"
    G.put(a,1,1,title,focused and "f" or "0",focused and "3" or "7")
    if w.ui then G.overlay(a,w.ui.buf,1,2)
    else G.put(a,1,2," Loading... ","0","d") end
    if not w.full then G.put(a,w.w,w.h+1,"/","8","e") end
    w.layer={rows=a,ui=w.ui,active=focused,title=w.title,w=w.w,h=w.h,full=w.full}
    return w.layer
end
function M:compose(base,only)
    local top=self:active()
    self.slide=nil
    for _,w in ipairs(self.windows) do
        if not w.hidden and w.space==self.space and (not only or top==w) then
            local rows=layer(w,w==top).rows
            if w==top and not w.restore and not self.menu and self.target.isColor() then
                local under={}
                for y=2,self.h-1 do
                    local r=base[y]
                    under[y]={r[1],r[2],r[3]}
                end
                self.slide={under=under,frame=base,w=w,rows=rows,x=w.x,y=w.y}
            end
            stamp(base,w.x,w.y,rows)
        end
    end
    return base
end
function M:moveFrame()
    local slide=self.slide
    local w=slide.w
    local first,last=min(slide.y,w.y),max(slide.y,w.y)+w.h
    for y=first,last do
        local dst,src=slide.frame[y],slide.under[y]
        dst[1],dst[2],dst[3]=src[1],src[2],src[3]
    end
    stamp(slide.frame,w.x,w.y,slide.rows)
    local x1,x2=min(slide.x,w.x),max(slide.x,w.x)+w.w-1
    slide.x,slide.y=w.x,w.y
    return slide.frame,{x1,first,x2,last}
end
return M
