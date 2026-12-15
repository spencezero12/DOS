local D={version="test",load=function(_,default) return default end}
assert(loadfile("src/filesystem/vfs.lua"))(D)
local norm=D.fs.norm
assert(norm("/a/b","../c") == "/a/c")
assert(norm("/","../../../etc//./file")=="/etc/file")
for _,path in ipairs({"/.system/boot","/a/../.txn","/bin/a\\b","/trailing.","/dir/*"}) do
    assert(not pcall(norm,"/",path))
end
D.copy=function(t) local d={} for k,v in pairs(t) do d[k]=v end return d end
D.sorted=function(t) local a={} for k in pairs(t) do a[#a+1]=k end return a end
D.log=error
assert(loadfile("src/process/scheduler.lua"))(D)
local k,p=D.process,{u={uid=1},env={},cwd="/"}
local seen={}
local a=k.spawn(p,"fg",function()
    seen[1]=select(2,coroutine.yield("char"))
    seen[2]=select(3,coroutine.yield("ipc"))
end,true)
local b=k.spawn(p,"bg",function() seen[3]=select(2,coroutine.yield("char")) end)
k.drain()
k.dispatch("char","x")
assert(seen[1]=="x" and seen[3]==nil)
k.send(b,a.pid,"ok")
k.drain()
assert(seen[2]=="ok" and a.code==0)
k.signal(p,b.pid,"TERM")
assert(b.code==143)
print("PASS paths, focus and IPC")
