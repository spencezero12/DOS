-- Restricted PNG reader. Bound both dimensions and expanded bytes before decoding.
local D=...
local band,bxor,shr=bit32.band,bit32.bxor,bit32.rshift
local function be(s,i)
    local a,b,c,d=s:byte(i,i+3)
    assert(d,"Truncated PNG")
    return ((a*256+b)*256+c)*256+d
end
local crc={}
for i=0,255 do
    local n=i
    for _=1,8 do n=bxor(shr(n,1),n%2==1 and 0xedb88320 or 0) end
    crc[i]=n
end
local function clock() return os.epoch and os.epoch("utc") or os.clock()*1000 end
local function checksum(s)
    local start=clock()
    local n=0xffffffff
    for i=1,#s do
        n=bxor(shr(n,8),crc[band(bxor(n,s:byte(i)),255)])
        if i%8192==0 and clock()-start>=35 then D.pause() start=clock() end
    end
    return bxor(n,0xffffffff)
end
local function huffman(lengths)
    local tree,counts,code={}, {},0
    for _,len in ipairs(lengths) do counts[len]=(counts[len] or 0)+1 end
    counts[0]=0
    for n=1,15 do
        code=code*2
        assert(code+(counts[n] or 0)<=2^n,"Invalid code lengths")
        if counts[n] then
            local level={}
            tree[n]=level
            for i,len in ipairs(lengths) do
                if len==n then level[code]=i-1 code=code+1 end
            end
        end
    end
    return tree
end
local order={16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
local lens={3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
local dist={1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577}
local function inflate(z,limit,sink)
    local start=clock()
    local a,b=z:byte(1,2)
    assert(b and a%16==8 and a<128 and band(b,32)==0 and (a*256+b)%31==0,"Invalid zlib header")
    local pos,cur,left=3,0,0
    local function bits(n)
        while left<n do
            assert(pos<=#z-4,"Truncated stream")
            cur=cur+z:byte(pos)*2^left
            left,pos=left+8,pos+1
        end
        local v=band(cur,2^n-1)
        cur,left=shr(cur,n),left-n
        return v
    end
    local function symbol(tree)
        local code=0
        for n=1,15 do
            code=code*2+bits(1)
            if tree[n] and tree[n][code] then return tree[n][code] end
        end
        error("Invalid Huffman code")
    end
    local function trees(kind)
        local literals,distances={},{}
        if kind==1 then
            for i=0,287 do literals[i+1]=i<144 and 8 or i<256 and 9 or i<280 and 7 or 8 end
            for i=1,32 do distances[i]=5 end
        else
            local nl,nd,nc=bits(5)+257,bits(5)+1,bits(4)+4
            local cl={}
            for i=1,19 do cl[i]=0 end
            for i=1,nc do cl[order[i]+1]=bits(3) end
            local t,all=huffman(cl),{}
            while #all<nl+nd do
                local v,count=symbol(t),1
                if v==16 then v,count=assert(all[#all],"Invalid repeat"),bits(2)+3
                elseif v==17 then v,count=0,bits(3)+3
                elseif v==18 then v,count=0,bits(7)+11 end
                assert(#all+count<=nl+nd,"Excess symbols")
                for _=1,count do all[#all+1]=v end
            end
            for i=1,nl do literals[i]=all[i] end
            for i=1,nd do distances[i]=all[nl+i] end
        end
        assert(literals[257]>0,"Missing end code")
        return huffman(literals),huffman(distances)
    end
    local ring,n,x,y={},0,1,0
    local function emit(byte)
        assert(n<limit,"Excess image data")
        ring[n%32768]=byte
        n=n+1
        x=(x+byte)%65521
        y=(y+x)%65521
        sink(byte)
        if n%4096==0 and clock()-start>=35 then D.pause() start=clock() end
    end
    local final,blocks=0,0
    repeat
        final=bits(1)
        local kind=bits(2)
        blocks=blocks+1
        assert(blocks<=4096 and kind~=3,"Invalid deflate block")
        if blocks%64==0 and clock()-start>=35 then D.pause() start=clock() end
        if kind==0 then
            cur,left=0,0
            local len=bits(16)
            assert(len+bits(16)==65535,"Corrupt stored block")
            for _=1,len do emit(bits(8)) end
        else
            local lt,dt=trees(kind)
            while true do
                local c=symbol(lt)
                if c<256 then emit(c)
                elseif c==256 then break
                else
                    local length=assert(lens[c-256],"Invalid length")
                    if c>=265 and c<=284 then length=length+bits(math.floor((c-261)/4)) end
                    local j=symbol(dt)
                    local back=assert(dist[j+1],"Invalid distance")
                    if j>=4 then back=back+bits(math.floor(j/2)-1) end
                    assert(back<=n,"Invalid back reference")
                    for _=1,length do emit(ring[(n-back)%32768]) end
                end
            end
        end
    until final==1
    assert(n==limit and pos==#z-3 and be(z,pos)==y*65536+x,"Corrupt zlib payload")
end
local function paeth(a,b,c)
    local u,v,w=math.abs(b-c),math.abs(a-c),math.abs(a+b-2*c)
    if u<=v and u<=w then return a elseif v<=w then return b else return c end
end
local function decode(s)
    assert(s:sub(1,8)=="\137PNG\r\n\26\n","Invalid PNG")
    local pos,parts,w,h,kind,bpp,palette,alpha,done,depth=9,{}
    while pos<=#s do
        local n=be(s,pos)
        assert(pos+11+n<=#s,"Truncated PNG chunk")
        local tag=s:sub(pos+4,pos+7)
        local data=s:sub(pos+8,pos+7+n)
        assert(checksum(tag..data)==be(s,pos+n+8),"PNG CRC mismatch")
        pos=pos+n+12
        if tag=="IHDR" then
            assert(not w and n==13,"Invalid IHDR")
            w,h=be(data,1),be(data,5)
            depth,kind=data:byte(9,10)
            bpp=({[0]=1,[2]=3,[3]=1,[4]=2,[6]=4})[kind]
            assert(w>0 and h>0 and w<=4096 and h<=4096 and w*h<=1048576,"PNG exceeds 1 megapixel")
            assert(bpp and (depth==8 or ((kind==0 or kind==3) and (depth==1 or depth==2 or depth==4)))
                and data:sub(11,13)=="\0\0\0","Use non-interlaced 8-bit PNG")
        elseif tag=="PLTE" then palette=data
        elseif tag=="tRNS" then alpha=data
        elseif tag=="IDAT" then parts[#parts+1]=data
        elseif tag=="IEND" then done=true break
        elseif tag:match("^[A-Z]") then error("Unsupported PNG chunk") end
    end
    assert(done and bpp and #parts>0,"Incomplete PNG")
    local rows,last,row,filter,col={},{},{},0,0
    local stride=math.ceil(w*bpp*depth/8)
    local function finishRow()
        local pixels={}
        for px=0,w-1 do
            local j=px*bpp+1
            local r,g,b,a=row[j],row[j+1],row[j+2],255
            if depth<8 then r=band(shr(row[math.floor(px*depth/8)+1],8-depth-px*depth%8),2^depth-1) end
            if kind==3 then
                local idx=r
                r,g,b=palette:byte(idx*3+1,idx*3+3)
                a=alpha and alpha:byte(idx+1) or 255
            elseif kind==0 or kind==4 then
                if kind==4 then a=g elseif alpha and alpha:byte(2)==r then a=0 end
                r=math.floor(r*255/(2^depth-1))
                g,b=r,r
            elseif kind==6 then a=row[j+3]
            elseif alpha and alpha:byte(2)==r and alpha:byte(4)==g and alpha:byte(6)==b then a=0 end
            pixels[px+1]=string.char(math.floor(r*a/255),math.floor(g*a/255),math.floor(b*a/255))
        end
        rows[#rows+1]=table.concat(pixels)
        last,row,col=row,{},0
    end
    inflate(table.concat(parts),h*(stride+1),function(v)
        if col==0 then filter=v assert(v<=4,"Invalid PNG filter") col=1 return end
        local a,b,c=row[col-bpp] or 0,last[col] or 0,last[col-bpp] or 0
        if filter==1 then v=v+a elseif filter==2 then v=v+b
        elseif filter==3 then v=v+math.floor((a+b)/2) elseif filter==4 then v=v+paeth(a,b,c) end
        row[col]=v%256
        col=col+1
        if col>stride then finishRow() end
    end)
    return w,h,rows
end
D.png=decode
