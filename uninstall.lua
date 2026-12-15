-- Keep unknown or changed files. A rename preserves the full backup without copying the disk.
local function get(path)
    if not fs.exists(path) or fs.isDir(path) then return nil end
    local f=assert(fs.open(path,"rb"))
    local s=f.readAll() or ""
    f.close()
    return s
end
assert(get("/dos/.owner")=="DOS1","No DOS installation")
assert(not fs.exists("/dos-install.state"),"Complete rollback with the installer first")
local path="/dos-uninstalled-"..os.epoch("utc")
assert(not fs.exists(path),"Backup path already exists")
print("Keep home, config and unknown files in "..path)
write("Keep the full system backup too? [Y/n] ")
local full=read():lower()~="n"
write("Type UNINSTALL to restore CraftOS: ")
if read()~="UNINSTALL" then print("Cancelled") return end
local startup=get("/startup.lua")
local ours=startup and startup==get("/dos/.system/startup.lua")
local remove=get("/dos-uninstall.lua")==get("/dos/.system/uninstall.lua") and fs.exists("/dos-uninstall.lua")
local restore=ours or not fs.exists("/startup.lua")
fs.move("/dos",path)
local ok,why=pcall(function()
    if ours then fs.delete("/startup.lua") end
    if restore and fs.exists(path.."/.startup-original") then fs.copy(path.."/.startup-original","/startup.lua") end
end)
if not ok then
    fs.move(path,"/dos")
    if ours and not fs.exists("/startup.lua") then fs.copy("/dos/.system/startup.lua","/startup.lua") end
    error(why,0)
end
if remove then fs.delete("/dos-uninstall.lua") end
if not full then
    local ledger=textutils.unserialize(get(path.."/.owned") or "{}") or {}
    local hash=assert(loadfile(path.."/.system/src/security/sha256.lua"))(function() sleep(0) end).hash
    for relative,digest in pairs(ledger) do
        if relative:match("^/%.system/") and not relative:find("..",1,true) and not relative:find("\\",1,true) then
            local data=get(path..relative)
            if data and hash(data)==digest then fs.delete(path..relative) end
        end
    end
end
print("CraftOS restored. Preserved data: "..path)
if not restore then print("Kept modified startup. Original is in .startup-original.") end
