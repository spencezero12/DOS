local H=dofile("tests/mocks.lua")
local disk=H.disk
disk["startup.lua"]="-- prior startup\n"
disk["other"]="foreign"
local offline=assert(loadfile("dist/dos-offline.lua"))
local function answers()
    H.input={"miko","es","sam","example1","example1","example2","example2","y"}
end
H.free=6000
assert(not pcall(offline))
H.free=1000000
answers()
H.failWrite="dos-uninstall.lua"
assert(not pcall(offline))
assert(not fs.exists("/dos") and disk["startup.lua"]=="-- prior startup\n")
answers()
offline()
assert(H.reboots==1 and fs.exists("/dos/.system") and not disk["dos/etc/shadow"]:find("example",1,true))
H.report("PASS clean install, rollback and capacity. Mock bytes",H.used())
H.input={"sam","example2","echo TESTSHELL","sleep 0.1 &","fg","sudo craftos","example2"}
assert(loadfile("/startup.lua"))()
local D=assert(H.ctx,table.concat(H.printed,"\n"))
assert(D.exit=="craftos" and #H.input==0 and table.concat(H.printed):find("TESTSHELL",1,true),table.concat(H.printed,"\n"))
H.report("PASS full boot, login, job, timer, sudo, CraftOS return")
D.exit=nil
local p={pid=12,env={}}
D.process.focus=p.pid
D.users.session(p,D.users.users.sam)
D.pause=function() end
local function run(s,expected,rc)
    local out,code=D.exec(p,s)
    assert(code==(rc or 0),s.." ["..tostring(code).."] "..out)
    if expected then assert(out==expected,s.." expected "..expected.." got "..out) end
    return out
end
local count=0
for name in pairs(D.commands) do
    local usage=run(name.." --help")
    assert(#usage>#name and run("man "..name)==usage)
    count=count+1
end
H.report("PASS help and man for",count,"commands")
run("pwd","/home/sam\n")
run("/bin/echo builtin","builtin\n")
assert(D.fs.exists(p,"/bin/ls"))
local temp=D.fs.temp(p)
assert(D.fs.exists(p,temp))
D.fs.cleanup(p)
assert(not D.fs.exists(p,temp))
run([[echo "hello $USER" > file; echo test >> file; cat < file | grep hello]],"hello sam\n")
run("echo z > x; echo a >> x; cat x | sort | head -n 1","a\n")
run("echo abc | grep z || echo ok","ok\n")
run([[export A=one; echo '$A' "$A" a\ b]],"$A one a b\n")
run([[fn greet 'echo $1'; greet world]],"world\n")
run([[alias ll 'ls -a'; echo a > here; echo h*]],"here\n")
run([[if 'grep nothing here' 'echo bad' 'echo good']],"good\n")
run([[repeat 2 'echo $i']],"1\n2\n")
run([[echo ']],nil,2)
run("cat /etc/shadow",nil,1)
for _,path in ipairs({"/etc/crontab","/etc/opt/task","/usr/bin/foreign","/home/foreign","/tmp-other","/var/log/new"}) do
    run("touch "..path,nil,1)
    assert(not fs.exists("/dos"..path))
end
run("rm /etc/profile",nil,1)
run("mkdir /etc/foreign",nil,1)
run("touch /tmp/allowed; rm /tmp/allowed")
run("mkdir own; chmod 500 own; touch own/unexpected",nil,1)
run("chmod 700 own; rmdir own")
run("echo data > /etc/hostname",nil,1)
run("mkdir box; touch box/a; ln -s box/a aliasfile; echo word > aliasfile; cat box/a","word\n")
run("ln -s /etc/shadow shadowlink; cat shadowlink",nil,1)
run("ln -s cycle cycle; cat cycle",nil,1)
run("echo foo | sed s/o/a/g | tr f b","baa\n")
run("echo a:b | cut -d : -f 2","b\n")
run("printf '%s %d' ok 7","ok 7")
run("echo hola | tee retained | wc","1 1 5\n")
run("cp retained copy; mv copy moved; rm moved")
run("chmod 000 retained; cat retained",nil,1)
run("chmod 600 retained; cat retained","hola\n")
run("echo Hello > retained")
H.failMove="/dos/home/sam/retained"
run("echo broken > retained",nil,1)
run("cat retained","Hello\n")
H.report("PASS shell, permissions, links, pipelines, redirection and write recovery")
local N=D.net
http={get=function(opts)
    if opts.url=="https://test/next" then return H.response("",302,{Location="/file"}) end
    return H.response("\0\255abc")
end}
run("wget https://test/next binary")
assert(disk["dos/home/sam/binary"]=="\0\255abc")
run("wget https://test/next binary",nil,1)
assert(not pcall(N.request,"https://test/",2))
assert(not pcall(N.request,"file:///bad"))
http.get=function() return nil,"offline" end
run("wget https://test/none missing",nil,1)
assert(not fs.exists("/dos/home/sam/missing"))
local page,links=N.html('<script>alert(1)</script><a href="../home">Home</a> <img src="/p.png">',"https://test/dir/a")
assert(not page:find("alert",1,true) and links[1].url=="https://test/home" and links[2].image)
H.input={"https://discord.com/api/webhooks/123/fake","@everyone","n"}
run("discord send","Cancelled\n")
H.input={"https://discord.com/api/webhooks/123/fake","@everyone","y"}
http.post=function(opts)
    assert(opts.redirect==false and opts.body:find('"parse":[]',1,true))
    return H.response("{}",200)
end
run("discord send","Sent\n")
H.report("PASS bounded binary HTTP, disconnect, browser and mock Discord consent")
run("apt update",nil,1)
D.users.session(p,D.users.users.root)
run("apt update","22 packages indexed\n")
run("apt install hello")
local budget=H.free
H.free=H.used()+3000
run("apt upgrade")
assert(not D.read("/var/lib/apt/rollback"))
H.free=budget
run("hello","Hello from DOS\n")
run("dpkg -r greetings",nil,1)
run("echo custom > /etc/opt/greetings; apt reinstall greetings; cat /etc/opt/greetings","custom\n")
run("apt remove hello; apt autoremove")
assert(not fs.exists("/dos/usr/bin/hello") and fs.exists("/dos/etc/opt/greetings"))
run("apt purge greetings")
assert(not fs.exists("/dos/etc/opt/greetings"))
run("apt remove dos-base",nil,1)
H.failMove="/dos/usr/bin/hello"
run("apt install hello",nil,1)
assert(not fs.exists("/dos/usr/share/greeting") and not D.packages.list().hello)
D.fs.write(p,"pkg.dospkg",H.file("dist/today.dospkg"))
run("dpkg -i pkg.dospkg")
run("dpkg -L today","/usr/bin/today\n")
local pkgs=D.packages.index()
pkgs.greetings.Depends={"hello"}
D.save("/var/cache/apt/index",{channel="stable",packages=pkgs})
run("apt install hello",nil,1)
pkgs.hello.Files["/usr/bin/hello"]="broken"
assert(not pcall(D.packages.check,pkgs.hello))
pkgs.hello.Files["/usr/bin/../../etc/passwd"]="x"
assert(not pcall(D.packages.check,pkgs.hello))
H.report("PASS local repository, dependencies, conflicts, config preservation, corruption, rollback and DPKG")
dofile("tests/apps.lua")(H,D,p,run)
run("groupadd lab; usermod sam lab")
assert(D.users.users.sam.gid==D.users.groups.lab)
run("groupdel lab",nil,1)
run("usermod sam users; groupdel lab")
H.input={"example3","example3"}
run("useradd guest")
assert(D.users.verify("guest","example3") and not D.users.verify("guest","incorrect"))
run("userdel guest")
run("service netd stop")
assert(run("service netd status"):find("DOWN"))
run("service netd disable")
assert(not D.services.enabled.netd)
run("service netd enable; service netd start")
assert(D.services.enabled.netd)
local ack=0
rednet={send=function() ack=ack+1 return true end}
D.peer.side="left"
local msg={kind="file",data="blob\0",n=12}
D.peer.accept(8,msg,"dos/1")
D.peer.accept(8,msg,"dos/1")
D.peer.accept(8,{kind="file",data=("a"):rep(9000),n=13},"dos/1")
assert(#D.peer.inbox==1 and ack==1)
run("netctl receive transfer","8> transfer\n")
assert(D.fs.read(p,"transfer")=="blob\0")
D.peer.close()
H.report("PASS groups, user creation/removal, service control and Rednet bounds/replay")
run("apt update")
local before=D.read("/var/lib/apt/status")
D.save("/var/lib/apt/rollback",{["/var/lib/apt/status"]={exists=true,data=before},["/usr/bin/aborted"]={exists=false}})
D.write("/var/lib/apt/status","bad")
D.write("/usr/bin/aborted","partial")
D.packages.recover()
assert(not D.read("/usr/bin/aborted") and D.read("/var/lib/apt/status")==before)
run("apt install --optional hello")
assert(D.packages.list().today)
local pkg=D.packages.index().greetings
pkg.Version="1.0.1"
local idx=D.packages.index()
idx.greetings=pkg
D.save("/var/cache/apt/index",{channel="stable",packages=idx})
H.free=H.used()+3000
run("apt upgrade",nil,1)
assert(D.packages.list().greetings.Version~="1.0.1" and not D.read("/var/lib/apt/rollback"))
H.free=budget
run("apt upgrade")
assert(D.packages.list().greetings.Version=="1.0.1")
D.write("/etc/apt/channel","testing")
run("apt update",nil,1)
assert(next(D.packages.index())==nil)
D.write("/etc/apt/channel","stable")
H.report("PASS interrupted package recovery, upgrade and channel isolation")
disk["dos/other.data"]="foreign"
disk["dos/etc/rc.d/enabled"]="bad"
H.input={"y"}
offline("repair")
assert(disk["dos/other.data"]=="foreign" and disk["dos/home/sam/retained"]=="Hello\n")
assert(not fs.exists("/dos/etc/rc.d/enabled"))
H.input={"n","UNINSTALL"}
assert(loadfile("/dos-uninstall.lua"))()
assert(disk["startup.lua"]=="-- prior startup\n" and disk.other=="foreign" and not fs.exists("/dos"))
local preserved=false
for path,body in pairs(disk) do if path:match("^dos%-uninstalled%-%d+/other.data$") and body=="foreign" then preserved=true end end
assert(preserved)
H.report("PASS repair, backup and removal")
