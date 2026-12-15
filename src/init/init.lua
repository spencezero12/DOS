local D=...
local K,U=D.process,D.users
function D.login(p)
    assert(U.users.root and U.shadow.root,"Damaged accounts. Run repair.")
    while not D.exit do
        local name="root"
        if D.mode~="single" then
            write(D.hostname.." login: ")
            name=read()
        end
        if U.verify(name,U.secret()) then
            D.log("Login "..name)
            U.session(p,U.users[name])
            if D.mode~="quiet" then print(D.language=="es" and "Bienvenido a DOS. Escribe help." or "Welcome to DOS. Type help.") end
            if D.mode~="single" and D.autostart then
                local ok=pcall(D.autostart,p)
                if not ok then printError("Desktop unavailable. Try dde --safe-mode") end
            end
            D.shell(p)
            if D.audio then D.audio.stop() end
            for id in pairs(p.jobs) do
                if K.tasks[id] then pcall(K.signal,D.admin,id,"TERM") end
            end
            D.log("Logout "..name)
            p.u=D.root
        else
            printError(D.language=="es" and "Acceso denegado" or "Login incorrect")
            K.sleep(p,2)
        end
    end
end
function D.init()
    if D.mode~="quiet" then print("DOS "..D.version.." / "..D.hostname) end
    local init=K.spawn(D.admin,"init",D.services.supervise)
    init.system=true
end
