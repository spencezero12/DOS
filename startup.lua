-- DOS automatic startup
local mode=...
if mode=="craftos" then return end
local f,e=loadfile("/dos/.system/src/boot/main.lua")
if not f then printError(e) print("CraftOS recovery: run dos-install repair") return end
local ok,why=pcall(f,mode,require)
if not ok then printError(why) end
