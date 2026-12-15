local D=...
local c,V,N,R=D.cmd,D.fs,D.net,D.peer
c("wget","URL PATH","Download a new file, up to 512 KiB.",function(p,a) return N.download(p,a[1],a[2]) end,2,2)
c("curl","URL","Return up to 256 KiB via HTTP GET.",function(_,a) return (N.request(a[1])) end,1,1)
c("ping","URL","Measure one HTTP GET in seconds. No ICMP.",function(_,a)
    local n=os.epoch("utc")
    local data=N.request(a[1])
    return ("%d bytes in %.3fs\n"):format(#data,(os.epoch("utc")-n)/1000)
end,1,1)
c("ip netstat","","Show local CC ID, modem, HTTP availability and DOS traffic counters.",function()
    return ("%s id=%d modem=%s http=%s requests=%d bytes=%d\n"):format(D.hostname,os.getComputerID(),
        R.side or "off",N.enabled and http and "on" or "off",N.requests,N.bytes)
end,0,0)
c("netctl","status|on|off|open SIDE|close|lookup HOST|send ID TEXT|put ID FILE|receive [PATH]",
    "Root changes network policy and manages the shared Rednet inbox. Transfers are unauthenticated.",function(p,a)
    local op=a[1]
    if op=="status" then return D.commands.ip.fn() end
    D.rootOnly(p)
    if op=="on" or op=="off" then D.write("/etc/http",op) N.enabled=op=="on"
    elseif op=="open" then R.open(assert(a[2],"Missing side")) D.write("/etc/modem",a[2])
    elseif op=="close" then R.close() D.write("/etc/modem","")
    elseif op=="lookup" then return R.send(p,nil,"hello",assert(a[2],"Missing name")).."\n"
    elseif op=="send" or op=="put" then
        local id=tonumber(a[2])
        assert(id and id>=0 and id%1==0 and a[3],"Expected ID and payload")
        local s=op=="send" and a[3] or V.read(p,a[3])
        return "Acknowledged by "..R.send(p,id,op=="send" and "text" or "file",s).."\n"
    elseif op=="receive" then
        local m=assert(R.inbox[1],"No messages")
        if m.kind=="file" then
            assert(a[2] and not V.exists(p,a[2]),"Supply a new destination")
            V.write(p,a[2],m.data)
        end
        table.remove(R.inbox,1)
        return m.id.."> "..(m.kind=="file" and a[2] or m.data).."\n"
    else error("Use netctl --help") end
end,1,3)
c("peripherals lsdev lsmod","[SIDE]","List detected types and optionally methods. lsmod shows logical drivers.",function(_,a)
    local items,out=D.devices.scan(),{}
    if a[1] then return table.concat(assert(items[a[1]],"Unknown device").methods," ").."\n" end
    for _,k in ipairs(D.sorted(items)) do out[#out+1]=k.." "..items[k].type end
    return table.concat(out,"\n").."\n"
end,0,1)
c("monitor","SIDE [TEXT]","Query size or write one row on a monitor.",function(_,a)
    assert(peripheral.getType(a[1])=="monitor","Monitor required")
    local m=peripheral.wrap(a[1])
    if a[2] then
        assert(not D.desktop or D.desktop.side~=a[1],"Monitor owned by DDE")
        m.write(a[2])
    end
    local w,h=m.getSize()
    return w.."x"..h.." cells\n"
end,1,2)
c("redstone","SIDE [on|off]","Read input or change output as root.",function(p,a)
    if a[2] then
        D.rootOnly(p)
        assert(a[2]=="on" or a[2]=="off","Expected on or off")
        redstone.setOutput(a[1],a[2]=="on")
    end
    return tostring(redstone.getInput(a[1])).."\n"
end,1,2)
c("turtle","","Show turtle fuel and selected slot.",function()
    assert(turtle,"No turtle")
    return "fuel "..turtle.getFuelLevel().." slot "..turtle.getSelectedSlot().."\n"
end,0,0)
c("mount","[SIDE NAME]","Map a disk read-only at /mnt/NAME for this boot.",function(p,a)
    if #a==0 then return textutils.serialize(V.mounts).."\n" end
    V.mount(p,a[1],assert(a[2],"Missing name"))
end,0,2)
c("umount","NAME","Remove a DOS disk mapping.",function(p,a) V.mount(p,nil,a[1]) end,1,1)
