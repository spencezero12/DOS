-- Opt-in, untrusted transport. Only explicitly requested transfers reach disk.
local D=...
local R={protocol="dos/1",opened={},inbox={},seen={},seq=0}
D.peer=R
function R.close()
    for side in pairs(R.opened) do
        if peripheral.getType(side)=="modem" then pcall(rednet.close,side) end
    end
    R.opened={}
    R.side=nil
end
function R.open(side)
    assert(peripheral.getType(side)=="modem","No modem")
    R.close()
    if not rednet.isOpen(side) then rednet.open(side) R.opened[side]=true end
    R.side=side
end
function R.accept(id,msg,proto)
    if not R.side or proto~=R.protocol or type(id)~="number" or type(msg)~="table"
        or type(msg.n)~="number" or msg.n~=msg.n or type(msg.data)~="string" or #msg.data>8192
        or not ({hello=true,here=true,text=true,file=true,ack=true})[msg.kind] then return end
    local key=id..":"..msg.n..":"..msg.kind
    for _,old in ipairs(R.seen) do if old==key then return end end
    if #R.seen>=64 then table.remove(R.seen,1) end
    R.seen[#R.seen+1]=key
    if msg.kind=="hello" then
        if msg.data==D.hostname then rednet.send(id,{kind="here",n=msg.n,data=D.hostname},proto) end
    elseif msg.kind=="text" or msg.kind=="file" then
        if #R.inbox>=8 then return end
        R.inbox[#R.inbox+1]={id=id,kind=msg.kind,data=msg.data}
        rednet.send(id,{kind="ack",n=msg.n,data=""},proto)
    end
end
function R.send(p,id,kind,data)
    assert(R.side and rednet.isOpen(R.side),"Use netctl open SIDE first")
    assert(#data<=8192,"Message exceeds 8192 bytes")
    R.seq=R.seq+1
    local msg={kind=kind,n=os.epoch("utc")+R.seq,data=data}
    if id then assert(rednet.send(id,msg,R.protocol),"Send failed") else rednet.broadcast(msg,R.protocol) end
    local timeout=D.process.timer(p,4)
    while true do
        local e,sender,reply,proto=os.pullEvent()
        if e=="timer" and sender==timeout then error("No response") end
        if e=="rednet_message" and proto==R.protocol and type(reply)=="table" and reply.n==msg.n
            and ((id==sender and reply.kind=="ack") or (not id and reply.kind=="here" and reply.data==data)) then
            return sender
        end
    end
end
