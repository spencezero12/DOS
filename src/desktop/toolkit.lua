-- DGTK draws into local glyph buffers only. Hit regions use window coordinates.
local D=...
local G=D.ext("dpx")
local T={}
local min,max,floor=math.min,math.max,math.floor
local function clamp(x,n) return max(1,min(n,x)) end
local Field={}
Field.__index=Field
function T.field(value,secret)
    value=value or ""
    return setmetatable({value=value,pos=#value,secret=secret},Field)
end
function Field:range()
    return min(self.anchor or self.pos,self.pos),max(self.anchor or self.pos,self.pos)
end
function Field:edit(e,k,mods,clip)
    local a,b=self:range()
    local old=self.value
    local function insert(s)
        s=s:gsub("[%c]"," "):sub(1,4096-#old+b-a)
        self.value,self.pos,self.anchor=old:sub(1,a)..s..old:sub(b+1),a+#s,nil
    end
    if e=="char" or e=="paste" then insert(k)
    elseif e=="key" then
        if mods.ctrl and k==keys.a then self.anchor,self.pos=0,#old
        elseif mods.ctrl and (k==keys.c or k==keys.x) and not self.secret then
            if a<b then clip.text=old:sub(a+1,b) if k==keys.x then insert("") end end
        elseif mods.ctrl and k==keys.v then insert(clip.text or "")
        elseif k==keys.backspace or k==keys.delete then
            if a==b then
                if k==keys.backspace then a=max(0,a-1) else b=min(#old,b+1) end
            end
            insert("")
        elseif k==keys.left or k==keys.right or k==keys.home or k==keys["end"] then
            self.anchor=mods.shift and (self.anchor or self.pos) or nil
            if k==keys.home then self.pos=0 elseif k==keys["end"] then self.pos=#old
            else self.pos=max(0,min(#old,self.pos+(k==keys.left and -1 or 1))) end
        end
    end
end
function Field:draw(ui,x,y,width)
    local s=self.secret and ("*"):rep(#self.value) or self.value
    local start=max(0,self.pos-width+1)
    self.start=start
    local a,b=self:range()
    ui:label(x,y,(s:sub(start+1)..(" "):rep(width)):sub(1,width),"0","e")
    local l=max(start,a)
    if not self.secret and l<b then ui:label(x+max(0,l-start),y,s:sub(l+1,min(start+width,b)),"f","3") end
    ui:label(x+self.pos-start,y,(s.." "):sub(self.pos+1,self.pos+1),"f","0")
end
local UI={}
UI.__index=UI
function T.new(w,h)
    return setmetatable({w=w,h=h,buf=G.canvas(w,h,"d"),hits={},focus=0},UI)
end
function UI:label(x,y,text,fg,bg)
    text=tostring(text):gsub("%c"," ")
    for _,color in ipairs({fg or "0",bg or "d"}) do
        assert(type(color)=="string" and (#color==1 or #color==#text) and not color:find("[^0-9a-f]"),"Invalid DGTK ink")
    end
    G.put(self.buf,x,y,text,fg or "0",bg or "d")
end
function UI:area(x,y,w,h,fn,hint)
    self.hits[#self.hits+1]={x=x,y=y,w=w,h=h,fn=fn,hint=hint}
end
function UI:hit(x,y)
    for i=#self.hits,1,-1 do
        local h=self.hits[i]
        if x>=h.x and y>=h.y and x<h.x+h.w and y<h.y+h.h then return h end
    end
end
function UI:button(x,y,title,cb,active,hint)
    self:label(x,y,title,active and "f" or "0",active and "3" or "e")
    self:area(x,y,#title,1,cb,hint or title)
    return x+#title+1
end
function UI:bar(y,items)
    local x,total=1,#items-1
    for _,v in ipairs(items) do total=total+#v[1] end
    for i,v in ipairs(items) do
        local title=v[1]
        if total>self.w then
            local n=#items-i+1
            title=title:sub(1,max(1,floor((self.w-x+2)/n)-1))
        end
        if x+#title-1>self.w then break end
        x=self:button(x,y,title,v[2],v[3],v[4] or v[1])
    end
end
function UI:progress(x,y,w,value,fn)
    local n=max(0,min(w,floor(value*w+.5)))
    self:label(x,y,(" "):rep(w),"0",("3"):rep(n)..("e"):rep(w-n))
    if fn then self:area(x,y,w,1,function(_,px) fn((px-x)/max(1,w-1)) end,"Drag to set") end
end
function UI:check(x,y,text,on,cb) return self:button(x,y,(on and "[x] " or "[ ] ")..text,cb,on) end
function UI:list(x,y,width,height,items,offset,selected,cb)
    local maximum=max(0,#items-height)
    offset=max(0,min(offset or 0,maximum))
    for j=1,height do
        local i=offset+j
        local s=items[i]
        if s then
            self:label(x,y+j-1,(s..(" "):rep(width)):sub(1,width),i==selected and "f" or "0",i==selected and "3" or "d")
            if cb then self:area(x,y+j-1,width,1,function(button,px,py,double) cb(i,button,double,px,py) end,s) end
        end
    end
    if maximum>0 then self:label(x+width-1,y+floor(offset/maximum*(height-1)),"#","3","e") end
    return offset
end
function UI:table(x,y,widths,rows)
    for i,row in ipairs(rows) do
        local left=x
        for k,v in ipairs(row) do
            self:label(left,y+i-1,tostring(v):sub(1,widths[k]),i==1 and "3" or "0")
            left=left+widths[k]+1
        end
    end
end
function UI:tabs(y,labels,active,select)
    local items={}
    local n=max(2,floor(self.w/#labels)-1)
    for i,label in ipairs(labels) do
        items[i]={label:sub(1,n),function() select(i) end,i==active}
    end
    self:bar(y,items)
end
function UI:icon(x,y,lines,color)
    for i,s in ipairs(lines) do self:label(x,y+i-1,s,color) end
end
function UI:colors(y,choose)
    for i=0,15 do
        local color=("%x"):format(i)
        self:label(i+1,y," ","0",color)
        self:area(i+1,y,1,1,function() choose(color) end,"Color "..color)
    end
end
function T.layout(kind,x,y,w,h,n,columns)
    local out={}
    local cols=kind=="row" and n or (kind=="grid" and columns or 1)
    local rows=math.ceil(n/cols)
    for i=0,n-1 do
        local l,t=i%cols,floor(i/cols)
        out[i+1]={x+floor(w*l/cols),y+floor(h*t/rows),floor(w/cols),floor(h/rows)}
    end
    return out
end
function T.dialog(win,label,value,accept,secret)
    win.modal={label=label,field=T.field(value,secret),accept=accept}
end
function T.menu(win,label,items,accept)
    assert(#items>0,"Empty selection")
    win.modal={label=label,items=items,accept=accept,pos=1}
end
function T.drawDialog(win,ui)
    local m=win.modal
    local y=math.max(1,floor((ui.h-(m.field and 3 or min(ui.h,#m.items+2)))/2)+1)
    ui.hits={}
    ui:label(1,y,(m.label..(" "):rep(ui.w)):sub(1,ui.w),"f","3")
    if m.field then
        m.field:draw(ui,1,y+1,ui.w)
        ui:button(1,y+2," OK ",function() T.answer(win,m.field.value) end,true)
        ui:button(7,y+2," Cancel ",function() win.modal=nil end)
    else
        local height=min(#m.items,ui.h-y-1)
        ui:list(1,y+1,ui.w,height,m.items,max(0,m.pos-height),m.pos,function(i) T.answer(win,i) end)
        ui:button(1,y+1+height," Cancel ",function() win.modal=nil end)
    end
end
function T.answer(win,v)
    local callback=win.modal.accept
    win.modal=nil
    callback(v)
end
function T.handle(win,e,k,x,y,twice,mods)
    local m=win.modal
    if m then
        if e=="key" and k==keys.escape then win.modal=nil
        elseif e=="key" and k==keys.enter then T.answer(win,m.field and m.field.value or m.pos)
        elseif m.field then m.field:edit(e,k,mods,win.wm.clip)
        elseif e=="key" and (k==keys.up or k==keys.down) then m.pos=clamp(m.pos+(k==keys.up and -1 or 1),#m.items)
        elseif e=="mouse_scroll" then m.pos=clamp(m.pos+k,#m.items) end
    end
    if e=="mouse_drag" and not m then
        local slider=win.ui:hit(x,y)
        if slider and slider.hint=="Drag to set" then slider.fn(k,x,y,twice) return true end
    end
    if e=="mouse_click" then
        local hit=win.ui:hit(x,y)
        if hit then
            if k==2 and hit.hint and not m then win.wm:notify(hit.hint) else hit.fn(k,x,y,twice) end
            return true
        end
    end
    return m~=nil
end
return T
