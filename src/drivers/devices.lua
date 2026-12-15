local D=...
local M={items={}}
D.devices=M
function M.scan()
    local items={}
    for _,side in ipairs(peripheral.getNames()) do
        local kind=peripheral.getType(side)
        if kind then
            items[side]={type=kind,methods=peripheral.getMethods(side) or {}}
            if not M.items[side] then D.log("Attached "..side.." "..kind) end
        end
    end
    for side in pairs(M.items) do if not items[side] then D.log("Detached "..side) end end
    M.items=items
    return items
end
function M.info()
    local w,h=term.getSize()
    return ("%s %s | %dx%d | ID %d\n"):format(term.isColor() and "Advanced" or "Basic",
        turtle and "Turtle" or (pocket and "Pocket" or "Computer"),w,h,os.getComputerID())
end
