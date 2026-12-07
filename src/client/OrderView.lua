return function(W,parent,t,selectOrder)
    local strip=W.make(parent,"ScrollingFrame",{BackgroundTransparency=1,BorderSizePixel=0,
        ScrollBarThickness=4,ScrollingDirection=Enum.ScrollingDirection.X,ScrollBarImageColor3=W.orange})
    local buttons,ids={},{}
    for i=1,6 do
        buttons[i]=W.text(strip,"",W.paper,function() selectOrder(ids[i]) end,15)
    end
    return function(s,now,selected,x,y,w,h,vertical)
        W.rect(strip,x,y,w,h)
        local width=if vertical then w-6 else math.clamp(w/math.max(1,#s.orders),124,200)
        local height=if vertical then 50 else h-4
        strip.ScrollingDirection=if vertical then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
        strip.CanvasSize=UDim2.fromOffset(if vertical then 0 else #s.orders*width,if vertical then #s.orders*height else 0)
        for i,b in ipairs(buttons) do
            local order=s.orders[i]
            b.Visible=order~=nil
            if order then
                ids[i]=order.orderId
                local left=math.max(0,math.ceil(order.deadline-now))
                b.Text=string.format("#%02d  %s\n%s %d   ·   %ds",order.number,t(order.recipeId),t("Guest"),order.slot,left)
                b.BackgroundColor3=if selected==order.orderId then W.orange elseif left<10 then W.red else W.paper
                W.rect(b,if vertical then 0 else (i-1)*width,if vertical then (i-1)*height else 0,width-4,height-3)
            end
        end
    end
end
