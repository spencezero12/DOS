-- Write a P6 wallpaper through the DOS VFS and select it for this desktop.
local sky=dos.gfx.createSurface(128,72)
sky:gradient(0x17254a,0x71c7ca)
sky:circle(96,24,10,0xf1d895,true)
sky:fillRect(1,49,128,24,0x302b39)
local path="sky.ppm"
assert(not dos.fs.exists(path),"Choose a different filename")
dos.fs.write(path,"P6\n128 72\n255\n"..table.concat(sky.rows))
dos.desktop.wallpaper(path)
sky:release()
dos.notifications.show("Wallpaper saved")
