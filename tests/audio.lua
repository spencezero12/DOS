local D={fs={},process={},sorted=function(t)
    local a={} for k in pairs(t) do a[#a+1]=k end table.sort(a) return a
end}
local speaker={stop=function() end}
local connected=true
peripheral={getType=function() return connected and "speaker" end,getNames=function() return connected and {"left"} or {} end,
    wrap=function() return speaker end}
local sources={}
function D.fs.stream(_,path)
    local data,pos=sources[path],1
    return {read=function(n)
        if pos>#data then return end
        local s=data:sub(pos,pos+n-1) pos=pos+#s return s
    end,close=function() end},#data
end
local function le(n,k)
    if k==0 then return "" end
    return string.char(n%256)..le(math.floor(n/256),k-1)
end
sources["test.wav"]="RIFF"..le(44,4).."WAVEfmt "..le(16,4)..le(1,2)..le(2,2)..le(24000,4)..le(96000,4)
    ..le(4,2)..le(16,2).."data"..le(8,4)..le(32767,2):rep(2)..le(32768,2):rep(2)
sources["test.pcm"]=string.char(128,255,0,127)
sources["bad.wav"]="NOT WAVE"
local A=assert(loadfile("src/audio/server.lua"))(D)
local song=A.open({},"test.wav")
assert(song.total==4)
assert(table.concat(song:nextBlock(),",")=="127,127,-128,-128")
assert(not pcall(A.open,{},"bad.wav"))
assert(not pcall(A.open,{},"bad.mp3"))
local buffer=A.mix({{samples={120,-100,10}},{samples={40,-70,-10}}},1)
assert(table.concat(buffer,",")=="127,-128,0")
local data={}
for i=1,1024 do data[i]=100*math.sin(i*2*math.pi*1024/48000) end
local wave,spectrum=A.analyze(data)
assert(#wave==48 and spectrum[9]>.7 and spectrum[9]>spectrum[3])
local attempts=0
function speaker.playAudio(samples)
    attempts=attempts+1
    assert(table.concat(samples,",")=="-128,-1,0,127")
    return attempts>1
end
song=A.open({},"test.pcm")
A.add(song,"music")
A.pump()
assert(A.waiting and A.pending and song.pos==0)
A.paused=true
A.handle("speaker_audio_empty","left")
assert(attempts==1 and song.pos==0)
connected=false A.paused=false
A.handle("peripheral_detach","left")
assert(attempts==1)
connected=true
A.handle("peripheral","left")
assert(attempts==2 and song.pos==4 and not A.pending)
A.handle("speaker_audio_empty","left")
assert(not A.playing)
if romDFPWM then
    D.require=function() return romDFPWM end
    sources["test.dfpwm"]=romDFPWM.make_encoder()({-20,40,-100,100,127,0,-1,-110})
    local t=A.open({},"test.dfpwm")
    assert(t.total==8 and #t:nextBlock()==8)
end
print("PASS DAS saturation, spectrum, mono, stereo, resampling, pause, backpressure and reconnect")
