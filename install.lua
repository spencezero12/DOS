-- DOS source installer. Pin both the commit and the expected payload digest.
-- The bootstrap carries its own verification primitive so no fetched code runs
-- before verification. tools/build.py --pin updates only these two constants.
local revision="5dad451480a00f210d65f80ab021c65e9e393c34"
local expected="43069af172c1ee99cc947bff90b6fdda2580314ffded02f3b3d54c5b66c1c6be"
local mode=...
assert(http and http.get and fs and bit32 and textutils and os.getComputerID,"Requires CC:Tweaked with HTTP enabled")
local function sha256(data)
    local pause=function() sleep(0) end
    local band,bxor,bnot,r,s=bit32.band,bit32.bxor,bit32.bnot,bit32.rrotate,bit32.rshift
    local K={
        0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
        0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
        0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
        0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
        0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
        0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
        0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
        0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
    local function be(x) return string.char(s(x,24),band(s(x,16),255),band(s(x,8),255),band(x,255)) end
    local function raw(msg)
        local n=#msg
        local H={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
        msg=msg.."\128"..string.rep("\0",(55-n)%64)..be(math.floor(n/536870912))..be(n*8)
        local w={}
        for offset=1,#msg,64 do
            if pause and offset>1 and offset%8192==1 then pause() end
            for i=0,15 do
                local j=offset+i*4
                local a,b,c,d=msg:byte(j,j+3)
                w[i]=((a*256+b)*256+c)*256+d
            end
            for i=16,63 do
                local x,y=w[i-15],w[i-2]
                w[i]=band(w[i-16]+bxor(r(x,7),r(x,18),s(x,3))+w[i-7]+bxor(r(y,17),r(y,19),s(y,10)),0xffffffff)
            end
            local a,b,c,d,e,f,g,h=table.unpack(H)
            for i=0,63 do
                local u=h+bxor(r(e,6),r(e,11),r(e,25))+bxor(band(e,f),band(bnot(e),g))+K[i+1]+w[i]
                local v=bxor(r(a,2),r(a,13),r(a,22))+bxor(band(a,b),band(a,c),band(b,c))
                h,g,f,e,d,c,b,a=g,f,e,band(d+u,0xffffffff),c,b,a,band(u+v,0xffffffff)
            end
            for i,x in ipairs({a,b,c,d,e,f,g,h}) do H[i]=band(H[i]+x,0xffffffff) end
        end
        for i=1,8 do H[i]=be(H[i]) end
        return table.concat(H)
    end
    local function hex(x) return (x:gsub(".",function(c) return ("%02x"):format(c:byte()) end)) end
    return hex(raw(data))
end
local base="https://raw.githubusercontent.com/spencezero12/DOS/"..revision.."/"
local function download(path)
    local h,_,failure=http.get({url=base..path,binary=true,redirect=false,timeout=20})
    if not h then
        if failure then failure.close() end
        error("Could not fetch "..path..". Check HTTP access or use the offline installer.")
    end
    local ok,data=pcall(function()
        assert(h.getResponseCode()==200,"Unexpected HTTP status")
        local content=h.read(131073) or ""
        assert(#content<=131072 and not h.read(1),"Source file too large")
        return content
    end)
    h.close()
    assert(ok,data)
    return data
end
print("DOS source installation "..revision:sub(1,12))
local manifest=assert(textutils.unserializeJSON(download("manifest.json")),"Invalid manifest")
assert(manifest.format==1 and #manifest.files<=80,"Unsupported manifest")
local files,hashes,total={},{},0
for i,path in ipairs(manifest.files) do
    assert(path:match("^[%w%./_%-]+$") and not path:find("..",1,true) and not files[path],"Invalid source path")
    print(("[%d/%d] %s"):format(i,#manifest.files,path))
    local data=download(path)
    total=total+#data
    assert(total<=256000,"Payload exceeds budget")
    files[path]=data
    hashes[i]=path.."\0"..sha256(data).."\n"
end
assert(sha256(table.concat(hashes))==expected,"Source integrity failure. No files installed.")
assert(load(files["src/boot/setup.lua"],"@setup","t",_ENV))(files,mode,revision,expected)
