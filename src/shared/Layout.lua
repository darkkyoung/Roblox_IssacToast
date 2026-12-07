-- Coordinates relative to the CoreUISafeInsets root. Short landscape docks orders at left.
return function(w,h)
    local side=h<361 and w>=490
    local rail=if side then math.clamp(math.floor(w*.24),132,224) else 0
    local width=math.min(760,w-rail-8)
    local row=math.clamp(math.floor((h-(side and 44 or 121))/4),36,56)
    local height=row*4+40
    return {side=side,rail=rail,row=row,width=width,x=rail+(w-rail-width)/2,y=h-height,height=height}
end
