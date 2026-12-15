-- Palette slots 0, 3, d, e and f form the stable UI.
local D=...
local base={0xeeeeee,0xe6ac73,0xd287ae,0x9278b5,0xf1d895,0x8acba6,0xf28f97,0x575267,
    0xa39bab,0x71c7ca,0xb4a0d3,0x6485bf,0x805657,0x24222b,0x302b39,0x191820}
local themes={night=base}
for name,values in pairs({light={0x292337,0x9474ca,0xf8f6fc,0xded6eb,0xebe6f5},
    classic={0xffffff,0x68ded1,0x27314b,0x17254a,0x17565c},
    dark={0xf1f3f4,0xffb457,0x222429,0x34363c,0x101014},mono={0xffffff,0xffffff,0,0,0}}) do
    local copy=D.copy(base)
    for i,index in ipairs({1,4,14,15,16}) do copy[index]=values[i] end
    if name=="mono" then for i=1,13 do copy[i]=0xffffff end end
    themes[name]=copy
end
return themes
