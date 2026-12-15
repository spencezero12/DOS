local D=...
local c,V=D.cmd,D.fs
local function source(p,a,s)
    if #a==0 then return s end
    local t={}
    for _,v in ipairs(a) do t[#t+1]=V.read(p,v) end
    return table.concat(t)
end
c("echo","[words]","Print arguments separated by spaces.",function(_,a) return table.concat(a," ").."\n" end)
c("printf","FORMAT [values]","Format %s, %d, %% and backslash-n.",function(_,a)
    local fmt=table.remove(a,1):gsub("\\n","\n")
    local i=0
    return (fmt:gsub("%%(.)",function(k)
        if k=="%" then return "%" end
        i=i+1
        if k=="s" then return a[i] or "" end
        assert(k=="d" and tonumber(a[i]),"Invalid format or number")
        return string.format("%d",a[i])
    end))
end,1)
c("cat","[files]","Concatenate files or stdin.",source)
c("tee","FILE","Save and repeat stdin.",function(p,a,s) V.write(p,a[1],s) return s end,1,1)
c("head tail","[-n COUNT] [FILE]","First or last lines. Default 10.",function(p,a,s,name)
    local n=10
    if a[1]=="-n" then table.remove(a,1) n=tonumber(table.remove(a,1)) end
    assert(n and n>=0 and n%1==0 and #a<=1,"Bad line count")
    local t=D.lines(source(p,a,s))
    if n==0 or #t==0 then return "" end
    local start=name=="head" and 1 or math.max(1,#t-n+1)
    return table.concat(t,"\n",start,math.min(#t,start+n-1)).."\n"
end,0,3)
c("grep","TEXT [FILE]","Select lines containing literal text.",function(p,a,s)
    local q=table.remove(a,1)
    local out={}
    for _,l in ipairs(D.lines(source(p,a,s))) do if l:find(q,1,true) then out[#out+1]=l.."\n" end end
    return table.concat(out),#out==0 and 1 or 0
end,1,2)
c("sort uniq wc","[FILE]","Sort lines, collapse adjacent duplicates or count newlines, words and bytes.",function(p,a,s,name)
    s=source(p,a,s)
    if name=="wc" then
        local _,lines=s:gsub("\n","")
        local _,words=s:gsub("%S+","")
        return ("%d %d %d\n"):format(lines,words,#s)
    end
    if s=="" then return "" end
    local t,out=D.lines(s),{}
    if name=="sort" then table.sort(t) end
    for i,line in ipairs(t) do if name=="sort" or line~=t[i-1] then out[#out+1]=line end end
    return table.concat(out,"\n").."\n"
end,0,1)
c("cut","-d SEP -f N [FILE]","Extract a field using a single delimiter.",function(p,a,s)
    local d,n=a[2],tonumber(a[4])
    assert(a[1]=="-d" and #d==1 and a[3]=="-f" and n and n>0 and n%1==0,"Invalid field")
    local out={}
    for _,line in ipairs(D.lines(a[5] and V.read(p,a[5]) or s)) do
        local start=1
        for i=1,n do
            local pos=line:find(d,start,true)
            if i==n then out[#out+1]=line:sub(start,(pos or #line+1)-1).."\n" break end
            if not pos then out[#out+1]="\n" break end
            start=pos+1
        end
    end
    return table.concat(out)
end,4,5)
c("tr","FROM TO","Translate bytes of stdin with equal-length sets.",function(_,a,s)
    assert(#a[1]==#a[2],"Set sizes differ")
    local t={}
    for i=1,#a[1] do t[a[1]:sub(i,i)]=a[2]:sub(i,i) end
    return (s:gsub(".",t))
end,2,2)
c("sed","s/OLD/NEW/[g] [FILE]","Literal substitution per line.",function(p,a,s)
    local old,new,g=a[1]:match("^s/([^/]+)/([^/]*)/(g?)$")
    assert(old,"Invalid substitution")
    local out={}
    for _,l in ipairs(D.lines(a[2] and V.read(p,a[2]) or s)) do
        out[#out+1]=l:gsub(old:gsub("(%W)","%%%1"),function() return new end,g=="g" and #l or 1).."\n"
    end
    return table.concat(out)
end,1,2)
c("more less","[FILE]","Read pages with arrows and Q.",function(p,a,s) D.tui.page("DOS",source(p,a,s)) end,0,1,true)
