return function(W,parent,t,selectOrder)
    local strip=W.make(parent,"ScrollingFrame",{BackgroundTransparency=1,BorderSizePixel=0,
        ScrollBarThickness=3,ScrollingDirection=Enum.ScrollingDirection.X,ScrollBarImageColor3=W.orange})
    local buttons,ids={},{}
    for i=1,6 do
        buttons[i]=W.text(strip,"",W.paper,function() selectOrder(ids[i]) end,14)
    end
    return function(s,now,selected,l)
        W.rect(strip,l.cardX,l.cardY,l.cardW,l.cardH)
        local width=math.clamp(l.cardW/math.max(1,#s.orders),99,158)
        strip.CanvasSize=UDim2.fromOffset(#s.orders*width,0)
        for i,b in ipairs(buttons) do
            local order=s.orders[i]
            b.Visible=order~=nil
            if order then
                ids[i]=order.orderId
                local left=math.max(0,math.ceil(order.deadline-now))
                b.Text=string.format("#%02d  ·  %ds\n%s",order.number,left,t(order.recipeId))
                if s.round.practice then b.Text=t(order.recipeId).."  ·  ∞" end
                b.BackgroundColor3=if selected==order.orderId then W.orange elseif left<10 then W.red else W.paper
                W.rect(b,(i-1)*width,0,width-4,44)
            end
        end
    end
end
