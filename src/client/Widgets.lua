local W={}
W.ink=Color3.fromRGB(32,43,56)
W.paper=Color3.fromRGB(255,246,222)
W.orange=Color3.fromRGB(255,169,74)
W.green=Color3.fromRGB(111,220,168)
W.red=Color3.fromRGB(254,134,114)
W.steel=Color3.fromRGB(208,222,225)
function W.make(parent,class,props)
    local obj=Instance.new(class)
    for k,v in pairs(props) do obj[k]=v end
    obj.Parent=parent
    return obj
end
function W.rect(obj,x,y,w,h)
    obj.Position=UDim2.fromOffset(math.floor(x),math.floor(y))
    obj.Size=UDim2.fromOffset(math.floor(w),math.floor(h))
end
function W.panel(parent,color)
    return W.make(parent,"Frame",{BorderSizePixel=0,BackgroundColor3=color or W.ink})
end
function W.text(parent,value,color,callback,maxSize)
    local obj=W.make(parent,callback and "TextButton" or "TextLabel",{
        BackgroundColor3=color or W.ink,TextColor3=color and W.ink or W.paper,BorderSizePixel=0,
        Text=value,TextScaled=true,TextWrapped=true,Font=Enum.Font.GothamBold})
    W.make(obj,"UITextSizeConstraint",{MinTextSize=9,MaxTextSize=maxSize or 16})
    W.make(obj,"UICorner",{CornerRadius=UDim.new(0,7)})
    if callback then obj.Activated:Connect(callback) end
    return obj
end
return W
