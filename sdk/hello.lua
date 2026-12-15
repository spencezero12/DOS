print("Hello, " .. dos.users.name)
print("Running as PID", dos.process.pid, "on", dos.config.get("HOSTNAME"))
for _, name in ipairs(dos.fs.list(".")) do print(name) end
