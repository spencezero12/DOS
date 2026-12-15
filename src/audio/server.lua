-- DAS. Mix signed mono PCM before the one hardware queue. Keep rejected blocks.
local D=...
local K=D.process
local A={volume=70,muted=false,paused=false,channels={},queue={},wave={},spectrum={},block=24576}
D.audio=A
local min,max,floor=math.min,math.max,math.floor
local function sat(n) return max(-128,min(127,floor(n+.5))) end
local function le(s,i)
    local a,b=s:byte(i,i+1)
    assert(b,"Truncated WAV header")
    return a+256*b
end
local function u32(s,i) return le(s,i)+65536*le(s,i+2) end
local function wav(read,size)
    local header=read(12)
    assert(header and header:sub(1,4)=="RIFF" and header:sub(9)=="WAVE","Expected RIFF WAV")
    local used,rate,bits,channels=12
    for _=1,64 do
        local chunk=read(8)
        assert(chunk and #chunk==8,"Missing WAV data")
        local tag,n=chunk:sub(1,4),u32(chunk,5)
        used=used+8
        assert(n<=size-used,"Truncated WAV")
        if tag=="data" then
            assert(rate and n>0 and n%(channels*bits/8)==0,"Invalid PCM data")
            return rate,bits,channels,n
        end
        assert(n<=65536,"WAV metadata too large")
        local data=read(n+n%2)
        used=used+n+n%2
        if tag=="fmt " then
            assert(data and n>=16 and le(data,1)==1,"WAV must be uncompressed PCM")
            channels,rate,bits=le(data,3),u32(data,5),le(data,15)
            assert((channels==1 or channels==2) and (bits==8 or bits==16)
                and rate>=8000 and rate<=96000,"Use 8/16-bit mono or stereo WAV at 8-96 kHz")
        end
    end
    error("Too many WAV chunks")
end
local function source(p,path)
    if path:match("^https?://") then
        local bytes=D.net.request(path,524288)
        local pos=1
        return {read=function(n)
            if pos>#bytes then return nil end
            local data=bytes:sub(pos,pos+n-1)
            pos=pos+#data
            return data
        end,close=function() bytes="" end},#bytes
    end
    return D.fs.stream(p,path)
end
function A.open(p,path)
    local ext=path:gsub("[?#].*$",""):lower():match("%.([%w]+)$")
    assert(ext=="dfpwm" or ext=="wav" or ext=="pcm","Use DFPWM, PCM or WAV")
    local f,size=source(p,path)
    local stream={path=path,volume=1,pos=0,format=ext,name=path:gsub("[?#].*$",""):match("[^/]+$")}
    local closed=false
    function stream:close() if not closed then closed=true pcall(f.close) end end
    local ok,err=pcall(function()
        assert(size>0 and size<=16777216,"Audio file must be 1 byte to 16 MiB")
        if ext=="dfpwm" then
            local decode=assert(D.require,"CC DFPWM API unavailable")("cc.audio.dfpwm").make_decoder()
            stream.total=size*8
            function stream:nextBlock()
                local bytes=f.read(A.block/8)
                if not bytes or #bytes==0 then return end
                return decode(bytes)
            end
        else
            local rate,bits,n,remaining=48000,8,1,size
            if ext=="wav" then rate,bits,n,remaining=wav(f.read,size) end
            local stride=n*bits/8
            stream.total=math.ceil(remaining/stride*48000/rate)
            stream.rate=rate
            local phase=0
            function stream:nextBlock()
                if remaining==0 then return end
                local frames=min(remaining/stride,max(1,floor(A.block*rate/48000)))
                local bytes=f.read(frames*stride)
                assert(bytes and #bytes==frames*stride,"Truncated audio block")
                remaining=remaining-#bytes
                local out={}
                while phase<frames*48000 do
                    local i=floor(phase/48000)*stride+1
                    local sum=0
                    for j=0,n-1 do
                        local index=i+j*bits/8
                        if bits==16 then
                            local v=le(bytes,index)
                            sum=sum+((v>=32768 and v-65536 or v)/256)
                        else
                            local v=bytes:byte(index)
                            sum=sum+(ext=="pcm" and (v>=128 and v-256 or v) or v-128)
                        end
                    end
                    out[#out+1]=sat(sum/n)
                    phase=phase+rate
                end
                phase=phase-frames*48000
                return out
            end
        end
    end)
    if not ok then stream:close() error(err,0) end
    return stream
end
function A.devices()
    local names={}
    for _,side in ipairs(peripheral.getNames()) do
        if peripheral.getType(side)=="speaker" then names[#names+1]=side end
    end
    table.sort(names)
    return names
end
local function output()
    if not A.side or peripheral.getType(A.side)~="speaker" then A.side=A.devices()[1] end
    if A.side then return peripheral.wrap(A.side) end
end
function A.mix(channels,gain)
    local buffer={}
    for _,track in ipairs(channels) do
        local amplitude=track.volume or 1
        for i,n in ipairs(track.samples) do buffer[i]=(buffer[i] or 0)+n*amplitude end
    end
    for i,n in ipairs(buffer) do buffer[i]=sat(n*gain) end
    return buffer
end
function A.analyze(samples)
    local n=min(1024,#samples)
    local wave,spectrum={},{}
    if n==0 then return wave,spectrum end
    for i=0,47 do wave[i+1]=samples[floor(n*i/48)+1] end
    -- Goertzel energy at logarithmically spaced frequencies, using the mixed data.
    for band=1,16 do
        local freq=64*2^((band-1)/2)
        local coeff=2*math.cos(2*math.pi*freq/48000)
        local x,y=0,0
        for j=1,n do x,y=samples[j]+coeff*x-y,x end
        spectrum[band]=min(1,math.sqrt(max(0,x*x+y*y-coeff*x*y))*2/(n*128))
    end
    return wave,spectrum
end
local function wake()
    if A.task and K.tasks[A.task.pid] then K.post(A.task.pid,"das") end
end
function A.stop()
    local speaker=output()
    if speaker and (A.playing or A.waiting) then pcall(speaker.stop) end
    for _,track in pairs(A.channels) do track:close() end
    A.channels,A.queue,A.wave,A.spectrum={},{},{},{}
    A.pending,A.waiting,A.playing,A.paused,A.lastError=nil,false,false,false,nil
end
function A.add(stream,channel,priority)
    assert(A.channels[channel] or #D.sorted(A.channels)<4,"Four audio channels maximum")
    local old=A.channels[channel]
    if old then old:close() end
    stream.priority=priority or 0
    A.channels[channel]=stream
    A.playing=true
    wake()
end
local function advance()
    local nextTrack=table.remove(A.queue,1)
    if nextTrack then
        local stream=A.open(nextTrack.p,nextTrack.path)
        A.add(stream,"music")
    end
end
local function refill()
    local parts={}
    for _,key in ipairs(D.sorted(A.channels)) do
        local stream=A.channels[key]
        local block=stream:nextBlock()
        if not block or #block==0 then
            stream:close()
            A.channels[key]=nil
            if key=="music" then advance() end
        else parts[#parts+1]={samples=block,volume=stream.volume,stream=stream} end
    end
    if #parts==0 then
        A.playing=next(A.channels)~=nil
        if A.playing then wake() end
        return
    end
    local high=false
    for _,part in ipairs(parts) do if part.stream.priority>0 then high=true end end
    if high then for _,part in ipairs(parts) do
        if part.stream.priority==0 then part.volume=part.volume*.5 end
    end end
    return {parts=parts,samples=A.mix(parts,1)}
end
function A.pump()
    if A.paused or A.waiting or not A.playing then return end
    local speaker=output()
    if not speaker then return end
    A.pending=A.pending or refill()
    local block=A.pending
    if not block then return end
    local accepted=speaker.playAudio(block.samples,A.muted and 0 or A.volume/100)
    A.waiting=true
    if not accepted then return end
    A.wave,A.spectrum=A.analyze(block.samples)
    for _,part in ipairs(block.parts) do part.stream.pos=part.stream.pos+#part.samples end
    A.pending=nil
end
function A.handle(e,side)
    if e=="speaker_audio_empty" and side==A.side then A.waiting=false
    elseif e=="peripheral_detach" and side==A.side then A.side,A.waiting=nil,false
    elseif e~="das" and e~="peripheral" then return end
    local ok,why=pcall(A.pump)
    if not ok then
        A.stop() A.lastError=tostring(why)
        D.log("DAS playback error")
        if D.desktop then D.desktop:notify("Audio stopped. Check device and format.") end
    end
end
function A.start(p)
    if A.task and K.tasks[A.task.pid] then return end
    A.task=K.spawn(p,"das",function()
        A.handle("das")
        while true do A.handle(os.pullEventRaw()) end
    end)
    A.task.system=true
end
function A.chime()
    local samples={}
    for i=1,4800 do samples[i]=sat(64*math.sin(i*math.pi/24)*(1-i/4800)) end
    local t={pos=0,volume=.55}
    function t:nextBlock() local nextSamples=samples samples=nil return nextSamples end
    function t:close() samples=nil end
    A.add(t,"notify",1)
end
function A.status()
    local s=A.channels.music
    return ("%s | %s | volume %d%s | queue %d\n%s"):format(A.side or "no speaker",
        A.paused and "paused" or A.playing and "playing" or "idle",A.volume,A.muted and " muted" or "",#A.queue,
        s and ("%s %.1f/%.1fs\n"):format(s.name,s.pos/48000,s.total/48000) or A.lastError or "")
end
function A.command(p,args)
    local op,v=args[1],args[2]
    if op=="devices" then return table.concat(A.devices(),"\n").."\n" end
    A.start(p)
    if op=="device" then
        assert(v and peripheral.getType(v)=="speaker","Expected Speaker name")
        local prev=output()
        if prev and A.playing then prev.stop() end
        A.side,A.waiting=v,false wake()
    elseif op=="status" then output()
    elseif op=="play" or op=="queue" then
        assert(v and output(),"Attach a Speaker and specify a file")
        if not v:match("^https?://") then v=D.fs.resolve(p,v) end
        if op=="queue" and A.channels.music then
            assert(#A.queue<16,"Queue full")
            A.queue[#A.queue+1]={p={u=D.copy(p.u),cwd=p.cwd},path=v}
        else
            local song=A.open(p,v)
            A.stop() A.add(song,"music")
        end
    elseif op=="stop" then A.stop()
    elseif op=="pause" then A.paused=true
    elseif op=="resume" then A.paused=false wake()
    elseif op=="volume" then
        local n=tonumber(v)
        assert(n and n>=0 and n<=100,"Volume 0-100") A.volume=floor(n)
    elseif op=="mute" or op=="unmute" then A.muted=op=="mute"
    elseif op=="test" then
        local speaker=assert(output(),"No Speaker")
        assert(not A.playing,"Stop music first")
        assert(speaker.playNote("harp",A.muted and 0 or A.volume/100,12),"Speaker busy")
    elseif op=="sound" then
        assert(v and not A.playing,"Specify a sound with playback stopped")
        local speaker=assert(output(),"No Speaker")
        assert(speaker.playSound(v,A.muted and 0 or A.volume/100),"Sound unavailable")
    else error("Use audio --help") end
    return A.status()
end
return A
