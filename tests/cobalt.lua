-- Expose the same fixture bytes to all interpreters. No host access from Lua.
local function noop() end
os={clock=function() return 0 end}
print=noop
io={open=function(name)
    local data=assert(files[name],name)
    return {read=function() return data end,close=noop}
end}
function loadfile(name) return load(assert(files[name],name),"@"..name,"t",_ENV) end
function dofile(name) return assert(loadfile(name))() end
local expect=dofile("dist/test-expect.lua")
local strings
local function romRequire(name)
    if name=="cc.expect" then return expect end
    assert(name=="cc.strings",name)
    return strings
end
local env=setmetatable({require=romRequire,dofile=function() return romRequire end},{__index=_G})
strings=assert(load(files["dist/test-strings.lua"],"@strings","t",env))()
assert(load(files["dist/test-textutils.lua"],"@textutils","t",env))()
romText=env
romDFPWM=assert(load(files["dist/test-dfpwm.lua"],"@dfpwm","t",env))()
dofile("tests/"..test..".lua")
return true
