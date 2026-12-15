local D=...
local U={accent=colors.cyan}
D.tui=U
function U.frame(fn)
    local original=term.current()
    local fg,bg=term.getTextColor(),term.getBackgroundColor()
    local blink=term.getCursorBlink()
    term.setCursorBlink(false)
    local ok,v=pcall(fn)
    term.redirect(original)
    term.setTextColor(fg)
    term.setBackgroundColor(bg)
    term.clear()
    term.setCursorPos(1,1)
    term.setCursorBlink(blink)
    if not ok then error(v,0) end
    return v
end
function U.row(y,text,selected,accent)
    local w,h=term.getSize()
    if y<1 or y>h then return end
    local color=term.isColor() and (accent and U.accent or colors.white) or colors.white
    term.setCursorPos(1,y)
    term.setBackgroundColor(selected and color or colors.black)
    term.setTextColor(selected and colors.black or color)
    term.write((text:gsub("%c"," "):sub(1,w)..(" "):rep(w)):sub(1,w))
    term.setBackgroundColor(colors.black)
    term.setTextColor(colors.white)
end
function U.panel(title,lines,offset,selected,footer)
    local w,h=term.getSize()
    U.row(1," DOS | "..title,true,true)
    for i=1,h-2 do
        local n=i+offset
        U.row(i+1,lines[n] or "",n==selected)
    end
    if #lines>h-2 then
        term.setCursorPos(w,2+math.floor((h-3)*offset/math.max(1,#lines-h+2)))
        term.write("#")
    end
    U.row(h,footer or "Up/Down  Enter  Q",false,true)
end
function U.wrap(s,w)
    local t={}
    for _,line in ipairs(D.lines(s)) do
        repeat
            local stop=#line>w and (line:sub(1,w):match("^.*()%s") or w) or #line
            t[#t+1]=line:sub(1,stop)
            line=line:sub(stop+1)
        until #line==0
    end
    return t
end
function U.input(label,secret)
    local _,h=term.getSize()
    U.row(h,"")
    term.setCursorPos(1,h)
    write(label.." ")
    return read(secret and "*" or nil)
end
function U.page(title,s,extra,action)
    return U.frame(function()
        local off,t,width=0
        while true do
            local w,h=term.getSize()
            if width~=w then width=w t=U.wrap(s,math.max(1,w-1)) end
            off=math.max(0,math.min(off,#t-h+2))
            U.panel(title,t,off,nil,extra or "Up/Dn PgUp/PgDn Q")
            local e,k=os.pullEvent()
            if e=="key" then
                if k==keys.q or k==keys.backspace then return end
                if k==keys.down then off=off+1 elseif k==keys.up then off=off-1
                elseif k==keys.pageDown then off=off+h-2 elseif k==keys.pageUp then off=off-h+2
                elseif action then local res=action(k) if res then return res end end
            elseif e=="mouse_scroll" then off=off+k end
        end
    end)
end
function U.menu(title,items)
    assert(#items>0,"No options")
    return U.frame(function()
        local pos=1
        while true do
            local _,h=term.getSize()
            local off=math.max(0,pos-h+2)
            U.panel(title,items,off,pos)
            local e,k,_,y=os.pullEvent()
            if e=="key" then
                if k==keys.q or k==keys.backspace then return end
                if k==keys.enter then return pos end
                if k==keys.up then pos=math.max(1,pos-1) end
                if k==keys.down then pos=math.min(#items,pos+1) end
            elseif e=="mouse_click" and y>1 and y<h and off+y-1<=#items then return off+y-1 end
        end
    end)
end
function U.progress(y,done,total)
    local w=term.getSize()
    U.row(y,("[%3d%% "):format(100*done/total)..("="):rep(math.floor((w-6)*done/total)).."]",false,true)
end
