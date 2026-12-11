local Panel={}
Panel.__index=Panel
local green=Color3.fromRGB(43,79,65)
local ink=Color3.fromRGB(253,248,226)
local function block(parent,kind,txt,xy,size)
    local o=Instance.new(kind)
    o.BackgroundColor3=green;o.BackgroundTransparency=.10;o.BorderSizePixel=0
    o.Font=Enum.Font.GothamMedium;o.TextColor3=ink;o.TextSize=15;o.TextWrapped=true;o.Text=txt
    o.Position=xy;o.Size=size;o.Parent=parent
    local c=Instance.new("UICorner");c.CornerRadius=UDim.new(0,8);c.Parent=o
    return o
end
function Panel.new(player,touch)
    local self=setmetatable({},Panel)
    local gui=Instance.new("ScreenGui");gui.Name="ToastCounter";gui.ResetOnSpawn=false;gui.DisplayOrder=5
    gui.Parent=player:WaitForChild("PlayerGui")
    self.gui=gui
    self.order=block(gui,"TextLabel","",UDim2.fromOffset(10,7),UDim2.new(.63,-16,0,34))
    self.book=block(gui,"TextButton","레시피",UDim2.new(1,-86,0,7),UDim2.fromOffset(76,34))
    self.recipe=block(gui,"TextLabel","",UDim2.fromScale(.5,.46),UDim2.new(.78,0,0,192))
    self.recipe.AnchorPoint=Vector2.new(.5,.5);self.recipe.Visible=false;self.recipe.ZIndex=4
    self.book.Activated:Connect(function() self.recipe.Visible=not self.recipe.Visible end)
    self.help=block(gui,"TextLabel","",UDim2.new(.5,0,1,-12),UDim2.new(.74,0,0,49))
    self.help.AnchorPoint=Vector2.new(.5,1)
    self.note=block(gui,"TextLabel","",UDim2.new(.5,0,0,48),UDim2.new(.67,0,0,30))
    self.note.AnchorPoint=Vector2.new(.5,0);self.note.Visible=false
    self.note.BackgroundColor3=Color3.fromRGB(139,85,49);self.untilTime=0
    self.cross=block(gui,"TextLabel","•",UDim2.fromScale(.5,.5),UDim2.fromOffset(14,18))
    self.cross.AnchorPoint=Vector2.new(.5,.5);self.cross.BackgroundTransparency=1;self.cross.Visible=false
    self.carry={}
    for i=1,4 do
        local b=block(gui,"TextButton",tostring(i),UDim2.new(.5,(i-2.5)*112,-0+1,-76),UDim2.fromOffset(106,34))
        b.AnchorPoint=Vector2.new(.5,1);b.TextSize=12;self.carry[i]=b
    end
    self.buttons={}
    if touch then
        for i,k in ipairs({"action","exit","discard","view"}) do
            self.buttons[k]=block(gui,"TextButton","",UDim2.new(1,-91,0,48+(i-1)*36),UDim2.fromOffset(80,32))
        end
    end
    return self
end
function Panel:hint(text)
    self.note.Text=text;self.note.Visible=true;self.untilTime=os.clock()+2.3
end
function Panel:label(part)
    local gui=Instance.new("BillboardGui")
    gui.Name="WorkLabel";gui.Adornee=part;gui.AlwaysOnTop=false
    gui.StudsOffsetWorldSpace=Vector3.new(0,.58,0);gui.Size=UDim2.fromOffset(82,22);gui.MaxDistance=32;gui.Parent=part
    local t=block(gui,"TextLabel","",UDim2.fromScale(0,0),UDim2.fromScale(1,1))
    t.TextSize=12;t.BackgroundTransparency=.22
    return t
end
return Panel
