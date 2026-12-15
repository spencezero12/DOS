-- DPX surfaces use packed RGB rows. Native glyph layers are kept separate.
local D=...
if not D.image then D.module("apps/image") end
local G={modes={low={128,96},standard={256,192},high={320,240},extended={640,480},ultra={800,600}}}
local floor,ceil,min,max,abs=math.floor,math.ceil,math.min,math.max,math.abs
local function clamp(n) return max(0,min(255,floor(n+.5))) end
local function rgb(n) return floor(n/65536)%256,floor(n/256)%256,n%256 end
local function pack(r,g,b) return clamp(r)*65536+clamp(g)*256+clamp(b) end
local function mix(x,y,a)
    local r,g,b=rgb(x)
    local u,v,w=rgb(y)
    return pack(r+(u-r)*a,g+(v-g)*a,b+(w-b)*a)
end
G.rgb,G.pack,G.mix=rgb,pack,mix
local function now() return os.epoch("utc") end
local Surface={}
Surface.__index=function(_,k) if k~="__index" then return Surface[k] end end
function G.resolution(target,mode)
    local w,h=target.getSize()
    local v=G.modes[mode] or {w*2,h*3}
    return {cols=w,lines=h,width=w*2,height=h*3,virtualWidth=v[1],virtualHeight=v[2]}
end
-- A CC pointer identifies a whole cell. Report its covered sample range,
-- never invent a more precise click than the device delivered.
function G.point(r,x,y,w)
    if x<1 or y<1 or x>r.cols or y>r.lines then return end
    local left,top=2*x-1,3*y-2
    return {x=x,y=y,u=w and x-w.x+1 or x,v=w and y-w.y or y,
        sx=left,sy=top,vx=1+floor((x-.5)*r.virtualWidth/r.cols),
        vy=1+floor((y-.5)*r.virtualHeight/r.lines)}
end
local function damage(s,x,y,w,h)
    local r=s.dirty
    if not r then s.dirty={x,y,x+w-1,y+h-1}
    else r[1],r[2],r[3],r[4]=min(x,r[1]),min(y,r[2]),max(x+w-1,r[3]),max(y+h-1,r[4]) end
end
function G.createSurface(w,h,color)
    assert(w>0 and h>0 and w%1==0 and h%1==0 and w*h<=480000 and w<=2048 and h<=2048,"DPX surface limit")
    local s=setmetatable({w=w,h=h,rows={}},Surface)
    s:clip()
    s:clear(color or 0)
    return s
end
function Surface:release() self.rows={} self.dirty=nil self.w,self.h=0,0 end
function Surface:clip(x,y,w,h)
    x,y=x or 1,y or 1
    self.x1,self.y1=max(1,x),max(1,y)
    self.x2,self.y2=min(self.w,x+(w or self.w)-1),min(self.h,y+(h or self.h)-1)
end
function Surface:clear(color)
    local row=string.char(rgb(color or 0)):rep(self.w)
    for y=1,self.h do self.rows[y]=row end
    damage(self,1,1,self.w,self.h)
end
function Surface:getPixel(x,y)
    x,y=max(1,min(self.w,floor(x))),max(1,min(self.h,floor(y)))
    return pack(self.rows[y]:byte(3*x-2,3*x))
end
function Surface:setPixel(x,y,c,alpha)
    x,y=floor(x+.5),floor(y+.5)
    if x<self.x1 or x>self.x2 or y<self.y1 or y>self.y2 or alpha==0 then return end
    local old=self:getPixel(x,y)
    if alpha then c=mix(old,c,max(0,min(1,alpha))) end
    if old==c then return end
    local row=self.rows[y]
    self.rows[y]=row:sub(1,x*3-3)..string.char(rgb(c))..row:sub(x*3+1)
    damage(self,x,y,1,1)
end
function Surface:fillRect(x,y,w,h,c,a)
    local x2,y2=min(x+w-1,self.x2),min(y+h-1,self.y2)
    x,y=max(x,self.x1),max(y,self.y1)
    if x>x2 or y>y2 then return end
    local fill=string.char(rgb(c)):rep(x2-x+1)
    for j=y,y2 do
        if a and a<1 then for i=x,x2 do self:setPixel(i,j,c,a) end
        else
            local row=self.rows[j]
            self.rows[j]=row:sub(1,x*3-3)..fill..row:sub(x2*3+1)
        end
    end
    damage(self,x,y,x2-x+1,y2-y+1)
end
function Surface:drawRect(x,y,w,h,c)
    self:fillRect(x,y,w,1,c) self:fillRect(x,y+h-1,w,1,c)
    self:fillRect(x,y,1,h,c) self:fillRect(x+w-1,y,1,h,c)
end
function Surface:drawLine(x,y,u,v,c,aa)
    local n=max(1,ceil(max(abs(u-x),abs(v-y))))
    assert(n<=8192,"Line exceeds budget")
    for i=0,n do
        local a,b=x+(u-x)*i/n,y+(v-y)*i/n
        if aa then
            for j=0,1 do for k=0,1 do
                local px,py=floor(a)+j,floor(b)+k
                self:setPixel(px,py,c,(1-abs(px-a))*(1-abs(py-b)))
            end end
        else self:setPixel(a,b,c) end
    end
end
function Surface:ellipse(x,y,rx,ry,c,solid)
    assert(rx>=0 and ry>0 and rx<=2048 and ry<=2048,"Invalid radius")
    if not solid then
        local n=ceil(7*max(rx,ry))
        for i=0,n do
            local a=2*math.pi*i/n
            self:setPixel(x+rx*math.cos(a),y+ry*math.sin(a),c)
        end
    else
        for j=-ry,ry do
            local l=floor(rx*math.sqrt(1-(j/ry)^2)+.5)
            self:fillRect(x-l,y+j,2*l+1,1,c)
        end
    end
end
function Surface:circle(x,y,r,c,solid) self:ellipse(x,y,r,r,c,solid) end
function Surface:polygon(points,c)
    for i,a in ipairs(points) do
        local b=points[i%#points+1]
        self:drawLine(a[1],a[2],b[1],b[2],c)
    end
end
function Surface:curve(x,y,m,n,u,v,c)
    local lastX,lastY=x,y
    for i=1,48 do
        local t=i/48
        local a,b=(1-t)^2*x+2*t*(1-t)*m+t*t*u,(1-t)^2*y+2*t*(1-t)*n+t*t*v
        self:drawLine(lastX,lastY,a,b,c,true)
        lastX,lastY=a,b
    end
end
function Surface:gradient(top,bottom,horizontal)
    local n=horizontal and self.w or self.h
    for i=1,n do
        local c=mix(top,bottom,(i-1)/max(1,n-1))
        if horizontal then self:fillRect(i,1,1,self.h,c) else self:fillRect(1,i,self.w,1,c) end
    end
end
-- Three by five display font. Each octal digit describes one row.
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?-.:/ "
local glyphs={"25755","65656","34443","65556","74647","74644","34553","55755","72227","11152","55655","44447",
    "57755","57555","25552","65644","25573","65655","34216","72222","55557","55552","55775","55255","55222","71247",
    "75557","26227","71247","71217","55711","74617","34757","71222","75757","75711","22202","61202","00700","00002","02020","11244","00000"}
local font={}
for i,rows in ipairs(glyphs) do
    local dots={}
    for j=1,5 do for k=0,2 do
        if bit32.band(tonumber(rows:sub(j,j)),2^(2-k))~=0 then dots[#dots+1]={k,j-1} end
    end end
    font[alphabet:sub(i,i)]=dots
end
function Surface:text(x,y,str,c,scale)
    scale=scale or 1
    for i=1,#str do
        local glyph=font[str:sub(i,i):upper()] or font["?"]
        for _,dot in ipairs(glyph) do
            self:fillRect(x+((i-1)*4+dot[1])*scale,y+dot[2]*scale,scale,scale,c)
        end
    end
end
function G.image(bytes)
    local w,h,rows=D.image.decode(bytes)
    local s=setmetatable({w=w,h=h,rows=rows},Surface)
    s:clip() damage(s,1,1,w,h)
    return s
end
function Surface:sample(x,y,method,dx,dy)
    if method=="area" and (dx>1 or dy>1) then
        local sum,r,g,b=0,0,0,0
        local x0,y0=x-dx/2+.5,y-dy/2+.5
        for j=floor(y0),ceil(y0+dy)-1 do
            local sy=min(j+1,y0+dy)-max(j,y0)
            for i=floor(x0),ceil(x0+dx)-1 do
                local weight=sy*(min(i+1,x0+dx)-max(i,x0))
                local a,c,d=rgb(self:getPixel(i,j))
                sum,r,g,b=sum+weight,r+weight*a,g+weight*c,b+weight*d
            end
        end
        return pack(r/sum,g/sum,b/sum)
    elseif method=="bilinear" or method=="area" then
        local i,j=floor(x),floor(y)
        return mix(mix(self:getPixel(i,j),self:getPixel(i+1,j),x-i),
            mix(self:getPixel(i,j+1),self:getPixel(i+1,j+1),x-i),y-j)
    end
    return self:getPixel(x+.5,y+.5)
end
function Surface:sprite(src,x,y,w,h,opt)
    opt=opt or {}
    w,h=w or src.w,h or src.h
    local slice=now()
    local a=opt.angle or 0
    local cos,sin=math.cos(a),math.sin(a)
    for j=max(0,self.y1-y),min(h-1,self.y2-y) do
        local row={}
        local first=max(0,self.x1-x)
        for i=first,min(w-1,self.x2-x) do
            local px,py=(i+.5)/w-.5,(j+.5)/h-.5
            local u,v=cos*px+sin*py,-sin*px+cos*py
            if opt.flip then u=-u end
            local sx,sy=(u+.5)*src.w+.5,(v+.5)*src.h+.5
            local c=src:sample(sx,sy,opt.filter,src.w/w,src.h/h)
            local alpha=opt.alpha or 1
            if abs(u)>.5 or abs(v)>.5 or c==opt.key then alpha=0 end
            if opt.mask then alpha=alpha*(opt.mask:getPixel(sx,sy)%256)/255 end
            if alpha<1 then c=mix(self:getPixel(x+i,y+j),c,alpha) end
            row[#row+1]=string.char(rgb(c))
        end
        if #row>0 then
            local line=self.rows[y+j]
            local k=(x+first-1)*3
            self.rows[y+j]=line:sub(1,k)..table.concat(row)..line:sub(k+3*#row+1)
            damage(self,x+first,y+j,#row,1)
        end
        if j%4==3 and D.process.current and now()-slice>=35 then D.pause() slice=now() end
    end
end
function Surface:fit(src,mode,filter)
    if mode=="tile" then
        assert(src.w>0 and src.h>0,"Empty tile")
        local repeatX=ceil(self.w/src.w)
        for j=self.y1,self.y2 do
            local tile=src.rows[(j-1)%src.h+1]:rep(repeatX)
            local row=self.rows[j]
            self.rows[j]=row:sub(1,self.x1*3-3)..tile:sub(self.x1*3-2,self.x2*3)..row:sub(self.x2*3+1)
        end
        damage(self,1,1,self.w,self.h)
        return
    end
    local w,h=src.w,src.h
    if mode=="stretch" then w,h=self.w,self.h
    elseif mode~="center" then
        local k=(mode=="fill" and max or min)(self.w/w,self.h/h)
        w,h=max(1,floor(k*w+.5)),max(1,floor(k*h+.5))
    end
    self:sprite(src,1+floor((self.w-w)/2),1+floor((self.h-h)/2),w,h,{filter=filter or "area"})
end
function G.palette(values)
    local palette={}
    for i,c in ipairs(values) do palette[i]={rgb(c)} end
    return palette
end
local digits="0123456789abcdef"
local function quant(p,pal)
    local best,k=math.huge,1
    for i,q in ipairs(pal) do
        local e=2*(p[1]-q[1])^2+4*(p[2]-q[2])^2+(p[3]-q[3])^2
        if e<best then best,k=e,i end
    end
    return k
end
local bayer={{0,8,2,10},{12,4,14,6},{3,11,1,9},{15,7,13,5}}
local function diffuse(row,x,c,err,k)
    row[x]=row[x] or {0,0,0}
    row[x][c]=row[x][c]+err*k/16
end
local function sampleRow(src,w,h,y,opt,pal,state,x1,x2)
    local line,nextError={},{}
    local dx,dy=src.w/w,src.h/h
    for x=x1,x2 do
        local p
        if dx==1 and dy==1 then p={src.rows[y]:byte(x*3-2,x*3)}
        else p={rgb(src:sample((x-.5)*dx+.5,(y-.5)*dy+.5,opt.filter,dx,dy))} end
        if opt.dither=="ordered" then
            local d=(bayer[(y-1)%4+1][(x-1)%4+1]-7.5)*3
            for k=1,3 do p[k]=clamp(p[k]+d) end
        elseif opt.dither=="floyd" then
            local correction=state.err[x] or {0,0,0}
            for k=1,3 do p[k]=clamp(p[k]+correction[k]) end
            local q=pal[quant(p,pal)]
            for k=1,3 do
                local e=p[k]-q[k]
                diffuse(state.err,x+1,k,e,7)
                diffuse(nextError,x-1,k,e,3)
                diffuse(nextError,x,k,e,5)
                diffuse(nextError,x+1,k,e,1)
            end
            p=q
        end
        line[x]=p
    end
    state.err=nextError
    return line
end
function G.canvas(w,h,bg)
    local a={w=w,h=h}
    local s,f,b=(" "):rep(w),("0"):rep(w),(bg or "f"):rep(w)
    for y=1,h do a[y]={s,f,b} end
    return a
end
function G.put(a,x,y,s,f,b)
    if not a[y] or x>a.w or x+#s<=1 then return end
    f,b=f or "0",b or "f"
    if #f==1 then f=f:rep(#s) end
    if #b==1 then b=b:rep(#s) end
    if x==1 and #s==a.w then a[y][1],a[y][2],a[y][3]=s,f,b return end
    local start,stop=max(1,2-x),min(#s,a.w-x+1)
    for i,v in ipairs({s,f,b}) do
        local old=a[y][i]
        a[y][i]=old:sub(1,max(0,x-1))..v:sub(start,stop)..old:sub(x+stop)
    end
end
function G.overlay(dst,src,x,y)
    for j=1,src.h do G.put(dst,x,y+j-1,table.unpack(src[j])) end
end
function G.convert(s,w,h,pal,opt,prior)
    opt=opt or {}
    local dst=prior or G.canvas(w,h)
    local state={err={}}
    local left,top,right,bottom=1,1,w,h
    if prior and not s.dirty then return dst end
    if prior and opt.dither~="floyd" and s.dirty then
        local r=s.dirty
        left=max(1,floor((r[1]-2)*w/s.w)+1)
        top=max(1,floor((r[2]-2)*h/s.h)+1)
        right=min(w,ceil((r[3]+1)*w/s.w))
        bottom=min(h,ceil((r[4]+1)*h/s.h))
    end
    -- Bounded to one conversion, so changes of palette and theme cannot leak.
    local native=s.w==w*2 and s.h==h*3 and (not opt.dither or opt.dither=="none")
    local tiles,count,slice={},0,now()
    for y=top,bottom do
        local line={}
        if not native then for i=1,3 do line[i]=sampleRow(s,w*2,h*3,(y-1)*3+i,opt,pal,state,left*2-1,right*2) end end
        local chars,fg,bg={},{},{}
        for x=left,right do
            local u=x*2
            local c,f,b
            if native then
                local j=y*3
                local tile=s.rows[j-2]:sub(u*3-5,u*3)..s.rows[j-1]:sub(u*3-5,u*3)..s.rows[j]:sub(u*3-5,u*3)
                local hit=tiles[tile]
                if hit then c,f,b=hit[1],hit[2],hit[3]
                else
                    local six={}
                    for k=1,6 do six[k]={tile:byte(k*3-2,k*3)} end
                    c,f,b=D.image.cell(six,pal,opt.quality)
                    if count<512 then tiles[tile]={c,f,b} count=count+1 end
                end
            else
                local six={line[1][u-1],line[1][u],line[2][u-1],line[2][u],line[3][u-1],line[3][u]}
                c,f,b=D.image.cell(six,pal,opt.quality)
            end
            if opt.mono then f,b=f:gsub("1","f"),b:gsub("1","f") end
            chars[#chars+1]=c fg[#fg+1]=f bg[#bg+1]=b
        end
        G.put(dst,left,y,table.concat(chars),table.concat(fg),table.concat(bg))
        if D.process.current and now()-slice>=35 then D.pause() slice=now() end
    end
    s.dirty=nil
    return dst
end
function G.output(target)
    local out={front={},target=target,frames=0,started=now(),stats={}}
    function out:present(a,inputTime,region)
        local start=now()
        local changed,calls=0,0
        local left,right=region and region[1] or 1,region and region[3] or a.w
        for y=region and region[2] or 1,region and region[4] or a.h do
            local old,row=self.front[y],a[y]
            local function same(x)
                return old and old[1]:byte(x)==row[1]:byte(x) and old[2]:byte(x)==row[2]:byte(x)
                    and old[3]:byte(x)==row[3]:byte(x)
            end
            if not old or old[1]~=row[1] or old[2]~=row[2] or old[3]~=row[3] then
                local x=left
                while x<=right do
                    if same(x) then x=x+1
                    else
                        local from=x
                        repeat x=x+1 until x>right or same(x)
                        -- One extra cell is cheaper than a second cursor move and blit.
                        while x<right and not same(x+1) do
                            x=x+1
                            repeat x=x+1 until x>right or same(x)
                        end
                        target.setCursorPos(from,y)
                        target.blit(row[1]:sub(from,x-1),row[2]:sub(from,x-1),row[3]:sub(from,x-1))
                        changed,calls=changed+x-from,calls+1
                    end
                end
                if not old then old={} self.front[y]=old end
                old[1],old[2],old[3]=row[1],row[2],row[3]
            end
        end
        self.frames=self.frames+1
        if changed>0 then self.visible=(self.visible or 0)+1 end
        local finish=now()
        local stats=self.stats
        stats.changed,stats.calls,stats.present=changed,calls,finish-start
        if inputTime then stats.input=finish-inputTime end
        if finish-self.started>=1000 then
            stats.fps=self.frames*1000/(finish-self.started)
            stats.visible=(self.visible or 0)*1000/(finish-self.started)
            self.frames,self.visible,self.started=0,0,finish
        end
        return stats
    end
    function out:render(s,opt)
        opt=opt or {}
        local w,h=target.getSize()
        local t=now()
        if self.source~=s or not self.back or self.back.w~=w or self.back.h~=h or self.options~=opt then
            self.source,self.back,self.options=s,nil,opt
        end
        local pal=opt.palette
        if opt.adaptive and not self.back and target.isColor() then
            local points={}
            for j=1,s.h,max(1,floor(s.h/32)) do for i=1,s.w,max(1,floor(s.w/48)) do
                points[#points+1]={rgb(s:getPixel(i,j))}
            end end
            pal=D.image.palette(points)
            for i,q in ipairs(pal) do target.setPaletteColor(2^(i-1),q[1]/255,q[2]/255,q[3]/255) end
            self.adaptive=pal
        elseif opt.adaptive then pal=self.adaptive end
        if not pal then
            pal={}
            if target.isColor() then
                for i=0,15 do
                    local r,g,b=target.getPaletteColor(2^i)
                    pal[i+1]={255*r,255*g,255*b}
                end
            else pal={{255,255,255},{0,0,0}} opt.mono=true end
        end
        self.back=G.convert(s,w,h,pal,opt,self.back)
        self.stats.convert=now()-t
        return self:present(self.back)
    end
    return out
end
function G.cache(capacity)
    local cache={data={},order={},used=0}
    function cache:get(k) return self.data[k] and self.data[k][1] end
    function cache:put(k,v,n)
        if n>capacity then return v end
        if self.data[k] then self.used=self.used-self.data[k][2]
        else self.order[#self.order+1]=k end
        self.data[k]={v,n}
        self.used=self.used+n
        while self.used>capacity do
            local key=table.remove(self.order,1)
            self.used=self.used-self.data[key][2] self.data[key]=nil
        end
        return v
    end
    return cache
end
return G
