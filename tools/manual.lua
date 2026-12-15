-- Read the registry without starting an interactive console.
local D={fs={},process={},users={},net={},peer={},tui={},packages={}}
for _,path in ipairs({"shell/dsh","commands/files","commands/text","commands/system",
    "commands/network","commands/packages","apps/native","apps/web","commands/update","commands/desktop"}) do
    assert(loadfile("src/"..path..".lua"))(D)
end
local names={}
for k in pairs(D.commands) do names[#names+1]=k end
table.sort(names)
local examples={
    audio="status",dde="--safe-mode",["dos-update"]="check",alias="ll 'ls -la'",apropos="directory",apt="install hello",bg="7",browser="https://example.com",
    calc="'(4+3)*5'",calendar="2026 12",cat="notes",cd="/tmp",chmod="600 notes",chown="sam notes",
    cp="notes copy",curl="https://example.com",cut="-d , -f 2 data.csv",
    discord="read CHANNEL_ID",dsh="demo.dsh sam",du=".",dpkg="-s hello",echo="'Hello DOS'",
    export="LANG=es",fg="7",file="notes",find=". note",fm="/home",fn="greet 'echo Hello $1'",
    grep="error notes",groupadd="lab",groupdel="lab",head="-n 3 notes",help="apt",
    hostname="miko",["if"]="'grep hi notes' 'echo found' 'echo absent'",image="photo.png right",
    kill="7 STOP",less="notes",ln="-s notes shortcut",ls="-lah",lua="hello.lua",man="wget",
    mkdir="lab",monitor="right Hello",more="notes",mount="left data",mv="notes newname",nano="notes",
    netctl="open left",nice="7 10",passwd="sam",ping="https://example.com",printf="'%s %d' DOS 1",
    redstone="back",["repeat"]="3 'echo $i'",rm="copy",rmdir="lab",sed="s/a/b/g notes",
    service="netd status",sleep="2",sort="notes",stat="notes",su="sam",sudo="apt update",
    tail="-n 2 notes",tee="copy",touch="notes",tr="abc ABC",tree="/home",umount="data",uniq="notes",
    useradd="sam",userdel="sam",usermod="sam +sudo",wc="notes",wget="https://example.com page.html",
    whereis="nano",which="grep"
}
print("# DOS commands\n")
print("Use \96man NAME\96 or \96NAME --help\96 in DSH. Replace example paths, PIDs, device names and channel IDs. Administrative operations affect your installation.\n")
print("| Usage | Behaviour | Example |\n| --- | --- | --- |")
for _,name in ipairs(names) do
    local spec=D.commands[name]
    local suffix=examples[name] or ""
    assert(spec.min==0 or #suffix>0,name)
    local example=(name.." "..suffix):gsub(" $","")
    if name=="tr" or name=="tee" then example="echo abc | "..example end
    local function safe(s) return (s:gsub("|","\\|")) end
    print(("| %s | %s | %s |"):format("\96"..safe(spec.usage:gsub(" $","")).."\96",safe(spec.info),"\96"..safe(example).."\96"))
end
