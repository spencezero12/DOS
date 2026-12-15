-- Offline calibration pattern. Run with lua pixels.lua, then image pixels.ppm.
local w,h=dos.term.size()
w,h=math.min(w*2,384),math.min(h*3,240)
assert(not dos.fs.exists("pixels.ppm"),"pixels.ppm already exists")
local rows={("P6\n%d %d\n255\n"):format(w,h)}
for y=0,h-1 do
    local row={}
    for x=0,w-1 do
        local r,g=math.floor(255*x/(w-1)),math.floor(255*y/(h-1))
        local b=math.floor(127.5*(1+math.cos(math.sqrt((x-w/2)^2+(y-h/2)^2)*0.6)))
        row[x+1]=string.char(r,g,b)
    end
    rows[#rows+1]=table.concat(row)
end
dos.fs.write("pixels.ppm",table.concat(rows))
print("Saved pixels.ppm",w,h)
