local D=...
local M={}
D.image=M
local floor,min,max=math.floor,math.min,math.max
local function checkpoint()
    local clock=os.epoch and function() return os.epoch("utc") end or function() return os.clock()*1000 end
    local mark=clock()
    return function() if clock()-mark>=35 then D.pause() mark=clock() end end
end
local hex="0123456789abcdef"
local function le(s,i) return s:byte(i)+s:byte(i+1)*256 end
local function long(s,i) return le(s,i)+le(s,i+2)*65536 end
local function bounds(w,h)
    assert(w and h and w*h>0 and w<=4096 and h<=4096 and w*h<=1048576,"Invalid dimensions")
end
function M.decode(s)
    if s:sub(1,4)=="\137PNG" then
        if not D.png then D.module("apps/png") end
        return D.png(s)
    end
    local slice=checkpoint()
    local rows={}
    if s:sub(1,2)=="BM" then
        local w,h,offset,bits=long(s,19),long(s,23),long(s,11),le(s,29)
        bounds(w,h)
        assert((bits==24 or bits==32) and long(s,31)==0,"Expected uncompressed 24/32-bit BMP")
        local stride=math.ceil(w*bits/32)*4
        assert(#s>=offset+stride*h,"Truncated bitmap")
        for y=1,h do
            local row={}
            for x=0,w-1 do
                local i=offset+(h-y)*stride+x*bits/8
                local b,g,r=s:byte(i+1,i+3)
                row[x+1]=string.char(r,g,b)
            end
            rows[y]=table.concat(row)
            if y%16==0 then slice() end
        end
        return w,h,rows
    end
    local w,h,first=s:match("^P6%s+(%d+)%s+(%d+)%s+255%s()")
    if w then
        w,h=tonumber(w),tonumber(h)
        bounds(w,h)
        assert(#s-first+1>=w*h*3,"Truncated PPM")
        for y=1,h do rows[y]=s:sub(first+(y-1)*w*3,first+y*w*3-1) end
        return w,h,rows
    end
    assert(s~="" and not s:find("[^%x \n\r]"),"Use PNG, BMP, P6 PPM or NFP. JPEG/WebP need conversion.")
    local lines=D.lines(s:gsub("\r",""))
    w=0
    for _,l in ipairs(lines) do w=max(w,#l) end
    bounds(w,#lines)
    for y,l in ipairs(lines) do
        local pixels={}
        for x=1,w do
            local code=tonumber(l:sub(x,x),16) or 15
            local r,g,b=term.nativePaletteColor(2^code)
            pixels[x]=string.char(floor(255*r),floor(255*g),floor(255*b))
        end
        rows[y]=table.concat(pixels)
    end
    return w,#lines,rows
end
-- Area average in squared RGB space. Never stretch the source to fit.
local function sample(rows,w,h,tw,th,x,y)
    local x0,x1,y0,y1=x*w/tw,(x+1)*w/tw,y*h/th,(y+1)*h/th
    local r,g,b,n=0,0,0,0
    for j=floor(y0),math.ceil(y1)-1 do
        local dy=min(y1,j+1)-max(y0,j)
        for i=floor(x0),math.ceil(x1)-1 do
            local a,c,d=rows[j+1]:byte(i*3+1,i*3+3)
            local weight=dy*(min(x1,i+1)-max(x0,i))
            r,g,b,n=r+weight*a*a,g+weight*c*c,b+weight*d*d,n+weight
        end
    end
    return {math.sqrt(r/n),math.sqrt(g/n),math.sqrt(b/n)}
end
local function mean(set)
    local r,g,b=0,0,0
    for _,p in ipairs(set) do r,g,b=r+p[1],g+p[2],b+p[3] end
    return {r/#set,g/#set,b/#set}
end
local function dist(a,b)
    return 2*(a[1]-b[1])^2+4*(a[2]-b[2])^2+(a[3]-b[3])^2
end
local function nearest(p,pal)
    local best,index=math.huge,1
    for j,q in ipairs(pal) do
        local d=dist(p,q)
        if d<best then best,index=d,j end
    end
    return index
end
local function palette(data)
    local slice=checkpoint()
    local groups={data}
    while #groups<16 do
        local score,pick,axis=0
        for i,group in ipairs(groups) do
            local low,high={255,255,255},{0,0,0}
            for _,p in ipairs(group) do
                for j=1,3 do low[j]=min(low[j],p[j]) high[j]=max(high[j],p[j]) end
            end
            for j=1,3 do
                local v=(high[j]-low[j])*math.sqrt(#group)
                if v>score then score,pick,axis=v,i,j end
            end
        end
        if not pick then break end
        local group=groups[pick]
        table.sort(group,function(a,b) return a[axis]<b[axis] end)
        local a,b={},{}
        for i,p in ipairs(group) do
            local dst=i<=#group/2 and a or b
            dst[#dst+1]=p
        end
        groups[pick],groups[#groups+1]=a,b
        slice()
    end
    local pal={}
    for i,g in ipairs(groups) do pal[i]=mean(g) end
    return pal
end
-- A sextant has five mask bits. Swap inks when the last sample is foreground.
M.palette=palette
-- Test the original two means and the nearest ink for each sample.
-- Restricting the search to this set bounds the cost at 28 pairs per cell.
local function refine(s,pal,x,y)
    local candidates,loss={},{}
    local function add(i)
        if loss[i] then return end
        candidates[#candidates+1]=i
        loss[i]={}
        for j=1,6 do loss[i][j]=dist(s[j],pal[i]) end
    end
    add(x) add(y)
    for i=1,6 do add(nearest(s[i],pal)) end
    local best=math.huge
    for i,a in ipairs(candidates) do
        for j=i+1,#candidates do
            local b=candidates[j]
            local err=0
            for k=1,6 do err=err+min(loss[a][k],loss[b][k]) end
            if err<best then x,y,best=a,b,err end
        end
    end
    return x,y
end
function M.cell(s,pal,quality)
    local a,b,wide=s[1],s[1],0
    for i=1,5 do for j=i+1,6 do
        local d=dist(s[i],s[j])
        if d>wide then a,b,wide=s[i],s[j],d end
    end end
    if wide>0 then
        for _=1,2 do
            local fg,bg={},{}
            for _,p in ipairs(s) do
                local t=dist(a,p)<dist(b,p) and fg or bg
                t[#t+1]=p
            end
            if #fg>0 and #bg>0 then a,b=mean(fg),mean(bg) end
        end
    end
    local x,y=nearest(a,pal),nearest(b,pal)
    if quality and wide>0 then x,y=refine(s,pal,x,y) end
    if dist(s[6],pal[x])<dist(s[6],pal[y]) then x,y=y,x end
    local mask=0
    for i=1,5 do if dist(s[i],pal[x])<dist(s[i],pal[y]) then mask=mask+2^(i-1) end end
    return string.char(128+mask),hex:sub(x,x),hex:sub(y,y)
end
function M.draw(t,w,h,rows,opt)
    opt=opt or {}
    local slice=checkpoint()
    local cols,lines=t.getSize()
    local ratio=min(cols*2/w,lines*3/h)*(opt.zoom or 1)
    local tw,th=max(1,floor(w*ratio)),max(1,floor(h*ratio))
    local ox,oy=floor((cols*2-tw)/2),floor((lines*3-th)/2)
    local function offset(center,pan)
        if center>=0 then return center,0 end
        local delta=max(center,min(-center,pan or 0))
        return center-delta,delta
    end
    ox,opt.x=offset(ox,opt.x)
    oy,opt.y=offset(oy,opt.y)
    local black={0,0,0}
    local function at(x,y)
        x,y=x-ox,y-oy
        if x<0 or y<0 or x>=tw or y>=th then return black end
        if opt.fast or (tw==w and th==h) then
            local start=floor((x+.5)*w/tw)*3+1
            return {rows[floor((y+.5)*h/th)+1]:byte(start,start+2)}
        end
        return sample(rows,w,h,tw,th,x,y)
    end
    local pal={{255,255,255},{0,0,0}}
    if t.isColor() and opt.pal then pal=opt.pal
    elseif t.isColor() then
        local points={}
        local stride=max(1,math.ceil(math.sqrt(tw*th/(opt.fast and 768 or 3072))))
        for y=0,th-1,stride do
            for x=0,tw-1,stride do points[#points+1]=at(x+ox,y+oy) end
            slice()
        end
        if ox>0 or oy>0 then
            for _=1,math.ceil(#points/16) do points[#points+1]=black end
        end
        pal=palette(points) opt.pal=pal
        for i,p in ipairs(pal) do t.setPaletteColor(2^(i-1),min(1,p[1]/255),min(1,p[2]/255),min(1,p[3]/255)) end
    end
    for y=0,lines-1 do
        local chars,fg,bg={},{},{}
        for x=0,cols-1 do
            local s={}
            for i=0,5 do s[i+1]=at(2*x+i%2,3*y+floor(i/2)) end
            local ch,f,b=M.cell(s,pal,opt.quality)
            if not t.isColor() then f,b=f:gsub("1","f"),b:gsub("1","f") end
            chars[x+1],fg[x+1],bg[x+1]=ch,f,b
        end
        t.setCursorPos(1,y+1)
        t.blit(table.concat(chars),table.concat(fg),table.concat(bg))
        slice()
    end
    return tw,th
end
function M.view(s,side,mode)
    local opt={zoom=1,x=0,y=0,fast=mode=="fast",quality=mode=="quality"}
    local w,h,rows=M.decode(s)
    if side then assert(peripheral.getType(side)=="monitor","Expected monitor") end
    local t=side and peripheral.wrap(side) or term.current()
    local old,scale={},side and t.getTextScale()
    local fg,bg,blink=t.getTextColor(),t.getBackgroundColor(),t.getCursorBlink()
    if t.isColor() then for i=0,15 do old[i]={t.getPaletteColor(2^i)} end end
    local ok,why=pcall(function()
        t.setCursorBlink(false)
        if side then t.setTextScale(0.5) end
        M.draw(t,w,h,rows,opt)
        while true do
            local e,k=os.pullEvent()
            if e=="key" and (k==keys.q or k==keys.backspace) then break end
            if e=="peripheral_detach" and k==side then error("Monitor detached") end
            local update=(not side and e=="term_resize") or (e=="monitor_resize" and k==side)
            if update then opt.pal=nil
            elseif e=="mouse_scroll" or (e=="char" and (k=="+" or k=="-")) then
                local up=k=="+" or (e=="mouse_scroll" and k<0)
                local n=max(1,min(8,opt.zoom*(up and 2 or .5)))
                update=n~=opt.zoom
                if update then opt.zoom,opt.x,opt.y=n,0,0 end
            elseif e=="key" then
                if k==keys.home then opt.zoom,opt.x,opt.y,update=1,0,0,true
                elseif k==keys.f then opt.fast,opt.quality,opt.pal,update=not opt.fast,opt.fast,nil,true
                elseif opt.zoom>1 then
                    if k==keys.left then opt.x,update=opt.x-10,true
                    elseif k==keys.right then opt.x,update=opt.x+10,true
                    elseif k==keys.up then opt.y,update=opt.y-9,true
                    elseif k==keys.down then opt.y,update=opt.y+9,true end
                end
            end
            if update then M.draw(t,w,h,rows,opt) end
        end
    end)
    pcall(function()
        for i,rgb in pairs(old) do t.setPaletteColor(2^i,table.unpack(rgb)) end
        if scale then t.setTextScale(scale) end
        t.setTextColor(fg) t.setBackgroundColor(bg) t.setCursorBlink(blink)
        t.clear() t.setCursorPos(1,1)
    end)
    if not ok then error(why,0) end
end
