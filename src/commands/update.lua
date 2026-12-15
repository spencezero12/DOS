-- Read release metadata as data. Only independently verified payloads reach setup.
local D=...
local base="https://raw.githubusercontent.com/spencezero12/DOS/"
local function fetch(path,limit)
    local s,_,final=D.net.request(base..path,limit)
    assert(final==base..path,"Unexpected update source")
    return s
end
local function descriptor()
    local source=fetch("develop/install.lua",16384)
    local pin=source:match('local revision="(%x+)"')
    local sha=source:match('local expected="(%x+)"')
    assert(pin and #pin==40 and sha and #sha==64,"Invalid update metadata")
    local name=assert(fetch(pin.."/VERSION",80):match("^([%w.%-]+)%s*$"),"Invalid version")
    return pin,sha,name
end
local function stage(pin,expected,name)
    local root=pin.."/"
    local manifest=assert(textutils.unserializeJSON(fetch(root.."manifest.json",8192)),"Invalid manifest")
    assert(manifest.format==1 and #manifest.files<=80,"Unsupported manifest")
    local files,hashes,total={},{},0
    for i,path in ipairs(manifest.files) do
        assert(path:match("^[%w%./_%-]+$") and not path:find("..",1,true) and not files[path],"Invalid path")
        local data=fetch(root..path,131072)
        total=total+#data
        assert(total<=256000,"Update exceeds base budget")
        files[path]=data
        hashes[i]=path.."\0"..D.hash(data).."\n"
        print(("DOS %d/%d"):format(i,#manifest.files))
    end
    assert(D.hash(table.concat(hashes))==expected and files.VERSION:match("^%S+")==name,"Update integrity failure")
    assert(files["src/boot/setup.lua"] and files["startup.lua"],"Incomplete system")
    return files
end
D.cmd("dos-update","[check]","Check develop or stage a verified update. The installer asks before replacing DOS.",function(p,a)
    assert(not a[1] or a[1]=="check","Use dos-update [check]")
    if not a[1] then D.rootOnly(p) end
    local pin,expected,name=descriptor()
    local msg=("Installed %s / available %s (%s)\n"):format(D.version,name,pin:sub(1,12))
    if pin==D.read("/.system/revision") or (not D.read("/.system/revision") and expected==D.read("/.system/digest")) then
        return msg.."Already current.\n"
    end
    if a[1] then return msg end
    assert(not D.packages.busy and not D.desktop,"Close DDE and package operations first")
    print(msg)
    write("Download and leave DSH for setup? [y/N] ")
    if read():lower()~="y" then return "Cancelled\n" end
    local files=stage(pin,expected,name)
    assert(not D.packages.busy,"Package operation started. Retry.")
    D.upgrade={files=files,pin=pin,digest=expected}
    D.exit="update"
end,0,1,true)
