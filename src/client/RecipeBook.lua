-- All drawings are native GUI shapes; no texture downloads or recipe duplicates.
return function(W,parent,t,catalog,guide,touch,toggle)
    local rect=W.rect
    local function chip(p,x,y,w,h,color,radius)
        local box=W.panel(p,color)
        rect(box,x,y,w,h)
        if radius then W.make(box,"UICorner",{CornerRadius=UDim.new(0,radius)}) end
        return box
    end
    local function icon(p)
        local b=W.text(p,"",W.orange,toggle)
        b.Name="RecipeBook"
        for _,x in ipairs({7,24}) do
            chip(b,x,10,15,23,W.ink,3)
            chip(b,x,8,15,22,W.paper,3)
            for i=1,3 do chip(b,x+3,9+i*4,9,2,W.ink) end
        end
        return b
    end
    local button=icon(parent)
    local shortcut=W.text(button,"E",W.ink,nil,11)
    rect(shortcut,15,30,16,14)
    shortcut.Visible=not touch
    local panel=W.panel(parent,W.ink)
    panel.Name="RecipeSheet"
    panel.Active=true
    panel.Visible=false
    W.make(panel,"UICorner",{CornerRadius=UDim.new(0,12)})
    local header=W.text(panel,t("Book"),nil,nil,19)
    local close=W.text(panel,t("Close"),W.orange,toggle)
    close.Modal=true
    local scroll=W.make(panel,"ScrollingFrame",{BackgroundColor3=W.paper,BorderSizePixel=0,
        ScrollBarThickness=5,ScrollingDirection=Enum.ScrollingDirection.Y,ScrollBarImageColor3=W.orange})
    local ids=catalog.ids()
    local page=1
    local lastWidth
    local function turn(delta)
        page=(page-1+delta)%#ids+1
        lastWidth=nil
    end
    local prev=W.text(panel,"‹",W.paper,function() turn(-1) end,24)
    local nextPage=W.text(panel,"›",W.paper,function() turn(1) end,24)
    prev.Visible=#ids>1
    nextPage.Visible=prev.Visible
    local function drawIcon(x,y,row)
        local c=Color3.fromRGB(unpack(row.rgb))
        if row.id=="Bread" then
            chip(scroll,x+3,y+6,22,17,c,3)
            chip(scroll,x+1,y,26,13,c,7)
            chip(scroll,x+6,y+5,16,15,W.paper,4)
        elseif row.sauce then
            chip(scroll,x+7,y+5,14,19,c,4)
            chip(scroll,x+11,y,6,7,W.ink,2)
            chip(scroll,x+7,y+11,14,6,W.orange)
        elseif row.id=="CornEgg" then
            chip(scroll,x+2,y+2,24,21,c,6)
            for i=1,3 do chip(scroll,x+2+i*5,y+5+i%2*8,5,5,W.orange,3) end
        else
            chip(scroll,x+2,y+1,23,23,c,row.id=="Ham" and 12 or 3)
            chip(scroll,x+7,y+6,5,5,W.paper,3)
            chip(scroll,x+14,y+13,4,4,W.paper,3)
        end
    end
    local function fill(width)
        scroll:ClearAllChildren()
        scroll.CanvasPosition=Vector2.new(0,0)
        local entry=guide(catalog,ids[page])
        local y=6
        local function line(value,x,at,w,h,size,color)
            local label=W.text(scroll,value,color or W.paper,nil,size)
            label.TextXAlignment=Enum.TextXAlignment.Left
            rect(label,x,at,w,h)
        end
        local function paragraph(value,maxSize,color)
            local count=utf8.len(value) or #value
            local lines=math.max(1,math.ceil(count*14/(width-32)))
            local h=math.max(26,lines*18+6)
            line(value,12,y,width-27,h,maxSize,color)
            y+=h+3
        end
        paragraph(t(entry.id),21)
        paragraph(t("BookLive"),14,W.orange)
        paragraph(t("Ingredients"),16,W.steel)
        for _,row in ipairs(entry.rows) do
            drawIcon(12,y+4,row)
            local middle=math.floor(width*.52)
            line(t(row.id).." × "..row.count,48,y,middle-50,32,15)
            local method=if row.seconds then string.format(t("PerFace"),row.seconds)
                elseif row.sauce then t("SauceStep") else t("NoHeat")
            line(method,middle,y,width-middle-10,32,14)
            y+=34
        end
        paragraph(t("Layers"),16,W.steel)
        local steps={}
        for i,id in ipairs(entry.layers) do
            table.insert(steps,t(if i==1 then "Bottom" elseif i==#entry.layers then "Top" else id))
        end
        table.insert(steps,t("Wrap"))
        paragraph(table.concat(steps," → "),15)
        paragraph(t("Method"),16,W.steel)
        local key=touch and t("TouchUse") or "E"
        paragraph(string.format(t("GrillGuide"),key),15)
        if entry.sauce then paragraph(string.format(t("SauceGuide"),key),15) end
        paragraph(string.format(t("PackGuide"),key,key),15)
        scroll.CanvasSize=UDim2.fromOffset(0,y+10)
    end
    local function update(open,l,w,h,canOpenWithKey)
        shortcut.Visible=not touch and (open or canOpenWithKey==true)
        rect(button,l.bookX,l.bookY,46,46)
        panel.Visible=open
        if not open then return end
        local width=math.min(540,w-14)
        local height=math.min(620,h-l.bookTop-5)
        rect(panel,(w-width)/2,l.bookTop,width,height)
        local nav=#ids>1 and 96 or 0
        header.Text=t("Book")..(#ids>1 and "  "..page.."/"..#ids or "")
        rect(header,6,3,width-nav-78,44)
        rect(prev,width-166,3,44,44)
        rect(nextPage,width-118,3,44,44)
        rect(close,width-70,3,64,44)
        rect(scroll,5,50,width-10,height-55)
        if lastWidth~=width then
            lastWidth=width
            fill(width-10)
        end
    end
    return {update=update,icon=icon}
end
