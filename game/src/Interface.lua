-- Screen-space interface. All labels are sized in logical pixels, including hint pins.
local RS=game:GetService("ReplicatedStorage")
local G=require(RS:WaitForChild("Game"))
local Layout=require(RS:WaitForChild("Layout"))
local Coach=require(RS:WaitForChild("Coach"))
local Lighting=game:GetService("Lighting")
local UIS=game:GetService("UserInputService")
local Ranking=require(RS:WaitForChild("Ranking"))
local E=G.Economy
local UI={}
UI.__index=UI
local at=UDim2.fromOffset
local rgb=Color3.fromRGB
local ink=rgb(38,36,47)
local muted=rgb(99,75,61)
local paper=rgb(255,246,222)
local white=rgb(255,255,249)
local orange=rgb(255,182,59)
local red=rgb(196,53,35)
local teal=rgb(9,107,92)
local mint=rgb(132,237,199)
local dim=rgb(243,222,187)
local function box(parent,x,y,w,h,color,rad,kind)
    local f=Instance.new(kind or "Frame")
    f.BorderSizePixel=0;f.Size=at(w,h);f.Position=at(x,y)
    if color then f.BackgroundColor3=color else f.BackgroundTransparency=1 end
    if rad and rad>0 then
        local r=Instance.new("UICorner");r.CornerRadius=UDim.new(0,rad);r.Parent=f
    end
    f.Parent=parent
    return f
end
local function label(parent,text,x,y,w,h,size,color,left)
    local t=box(parent,x,y,w,h,nil,0,"TextLabel")
    t.Text=text;t.TextColor3=color or ink;t.Font=Enum.Font.GothamBold
    t.TextSize=size;t.TextXAlignment=left and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
    t.TextWrapped=true;t.RichText=false
    return t
end
local crust=rgb(94,46,29)
local caramel=rgb(237,134,47)
local tomato=rgb(226,73,43)
local function edge(f,color,thickness)
    local line=Instance.new("UIStroke")
    line.Color=color;line.Thickness=thickness or 2
    line.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;line.Parent=f
end
local function btn(parent,text,x,y,w,h,color,tc,fn,size)
    local b=box(parent,x,y,w,h,color,math.min(12,h/3),"TextButton")
    b.Font=Enum.Font.GothamBold;b.Text=text;b.TextColor3=tc;b.TextSize=size or 18
    if color and h>=38 then
        edge(b,color==ink and rgb(74,60,61) or color==teal and rgb(6,79,71) or color==paper and crust or color==orange and caramel or color,1.6)
    end
    b.Activated:Connect(fn)
    return b
end
-- A flat recipe illustration with actual filling colors. No offscreen 3D camera.
local colors={Egg=rgb(255,206,61),Ham=rgb(247,119,114),Bacon=rgb(185,61,44),
    Pickle=rgb(47,136,78),Cabbage=rgb(135,185,60),Cheese=rgb(255,159,30),Sauce=tomato}
local function icon(parent,r,x,y,w)
    local root=box(parent,x,y,w,w)
    root.Name="ToastArt"
    local function part(a,b,c,d,color,radius,angle)
        local m=box(root,a*w/64,b*w/64,c*w/64,d*w/64,color,radius and radius*w/64)
        if angle then m.Rotation=angle end
        return m
    end
    local layers=G.recipes[r].layers
    local n=#layers-2
    local top=35-n*3.6
    part(6,49,52,7,rgb(213,156,97),4).BackgroundTransparency=.43
    part(6,top,52,53-top,crust,8)
    part(9,40,46,10,caramel,6)
    part(11,41,42,5,rgb(255,208,114),3)
    for i=2,#layers-1 do
        local k=layers[i]
        local dy=43-(i-1)*3.6
        part(i%2==0 and 4 or 7,dy,52,4.5,colors[k],2,i%2==0 and -3 or 2)
        if k=="Cheese" then part(37,dy+.4,7,7,colors[k],1,45) end
    end
    part(5,top-10,54,19,crust,8)
    part(7,top-11,50,17,caramel,7)
    part(8,top-12,48,15,rgb(255,204,104),7)
    part(12,top-10,40,4,rgb(255,231,157),2)
    for i=0,2 do part(18+10*i,top-9,4,10,rgb(170,74,32),2,32) end
    return root
end
local function checks(root,x,y,n,size,c)
    for i=0,n-1 do box(root,x+i*size,y+i%2*size,size,size,c) end
end
local function egg(root,x,y)
    local e=box(root,x,y,39,31,white,15)
    e.Rotation=-12
    edge(e,crust,1.5)
    box(e,3,-3,21,20,white,10)
    box(e,11,6,19,19,caramel,10)
    box(e,11,5,18,17,orange,9)
    box(e,15,8,6,4,white,2)
end
local function card(parent,x,y,w,h)
    local sh=box(parent,x,y+5,w,h,ink,19)
    sh.BackgroundTransparency=.54
    local body=box(parent,x,y,w,h,paper,19)
    edge(body,crust,2.5)
    local count=math.floor((w-50)/24)
    local dx=(w-count*24)*.5
    for i=0,count-1 do
        box(body,dx+24*i,-3,24,12,i%2==0 and tomato or rgb(255,205,130),5)
    end
    return body
end
local function seconds(t)
    local n=math.max(0,math.ceil(t))
    return string.format("%d:%02d",math.floor(n/60),n%60)
end
function UI.new(player,uid,send,touch)
    local self=setmetatable({uid=uid,send=send,touch=touch,settings={music=.27,effects=.8,sensitivity=1,light=0,help=true,shadows=false},
        cards={},marks={},messageUntil=0,selected=1},UI)
    UIS.InputChanged:Connect(function(input)
        local drag=self.drag
        if drag and (input==drag.touch or not drag.touch and input.UserInputType==Enum.UserInputType.MouseMovement) then
            drag.apply(input.Position.X)
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if self.drag and (input==self.drag.touch or not self.drag.touch and input.UserInputType==Enum.UserInputType.MouseButton1) then self.drag=nil end
    end)
    UIS.WindowFocusReleased:Connect(function() self.drag=nil end)
    local gui=Instance.new("ScreenGui")
    gui.Name="MorningClub";gui.ResetOnSpawn=false;gui.IgnoreGuiInset=true;gui.DisplayOrder=7
    gui.ScreenInsets=Enum.ScreenInsets.None;gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
    gui.Parent=player:WaitForChild("PlayerGui")
    self.gui=gui
    Lighting.GlobalShadows=false
    self.emptyRows={};self.rankSheets={};self.pinEpoch=0
    self.ranks={};self.previousRanks={};self.season=1;self.previousSeason=0;self.archive=false;self.category=1;self.party=2;self.tier=1;self.duelFilter=1
    self.root=box(gui,0,0,1280,720)
    self.scale=Instance.new("UIScale");self.scale.Parent=self.root
    self.board=box(self.root,0,0,1280,720)
    self.hud=box(self.root,0,0,1280,720)
    self.overlay=box(self.root,0,0,1280,720)
    self.transitionLayer=box(self.root,0,0,1280,720)
    self.transitionLayer.ZIndex=30;self.transitionLayer.Visible=false
    local h=self.hud
    self.score=box(h,18,66,240,86,ink,15)
    edge(self.score,crust)
    egg(self.score,10,14)
    self.clock=label(self.score,"",51,4,90,46,23,orange)
    box(self.score,141,10,2,33,rgb(93,80,85),1)
    self.points=label(self.score,"",146,3,92,26,18,white)
    self.combo=label(self.score,"",139,29,101,20,14,mint)
    for _,line in ipairs({self.points,self.combo}) do
        local cap=Instance.new("UITextSizeConstraint")
        cap.MinTextSize=10;cap.MaxTextSize=line.TextSize;cap.Parent=line
        line.TextWrapped=false;line.TextScaled=true
    end
    self.stageStrip=box(self.score,10,54,220,24,rgb(62,57,72),8)
    self.stageFill=box(self.stageStrip,0,0,0,24,teal,8)
    self.stageText=label(self.stageStrip,"",4,0,212,24,13,white)
    self.stageText.TextScaled=true
    self.apron=box(self.score,12,55,216,20)
    checks(self.apron,0,5,8,5,orange)
    checks(self.apron,176,5,8,5,orange)
    label(self.apron,"TOAST  RUSH",41,0,134,20,15,paper)
    self.guide=box(h,0,0,544,56,ink,17)
    edge(self.guide,crust)
    self.pill=box(self.guide,8,8,96,40,orange,12)
    self.held=label(self.pill,"",0,0,96,40,16,ink)
    self.tip=label(self.guide,"",112,4,421,48,18,white)
    self.hint=box(h,0,0,476,34,teal,12)
    self.hintText=label(self.hint,"",6,1,464,32,16,white)
    self.msg=box(h,0,0,490,44,ink,14)
    self.msgText=label(self.msg,"",6,0,478,44,18,orange)
    self.recipe=btn(h,touch and "레시피" or "레시피 [R]",0,0,113,50,paper,ink,function() self:toggle("book") end,16)
    self.settingsBtn=btn(h,touch and "설정" or "설정 [K]",0,0,98,50,paper,ink,function() self:toggle("settings") end,16)
    self.back=btn(h,"영업 선택",0,0,113,38,ink,white,function()
        if self.data.diff==0 then send("home") else self:open("quit") end
    end,16)
    self.pages=btn(h,"",0,0,119,38,teal,white,function() send("page") end,15)
    self.duel=box(h,0,0,240,36,teal,10)
    self.vs=label(self.duel,"",3,0,234,36,16,white)
    self.exit=btn(h,"나가기",0,0,116,50,paper,ink,function()
        local s=self.data.state
        send(s.cooks[uid] and "exit" or "enter")
    end)
    -- One hit surface, including the shortcut chip. Touch and walk use the plain button.
    self.exitKeys=box(self.exit,0,0,194,50)
    label(self.exitKeys,"나가기",4,0,65,50,17,ink)
    local keys=box(self.exitKeys,68,9,118,32,ink,8)
    label(keys,"S / Backspace",0,0,118,32,14,white)
    self.exitKeys.Visible=false
    self.supplyStatus=box(h,0,0,352,38,ink,11)
    self.statusText=label(self.supplyStatus,"",4,1,344,36,16,white)
    self.supplyStatus.Visible=false
    self.undo=btn(h,"원위치",0,0,94,50,paper,ink,function() send("cancel") end)
    self.undo.Name="UndoItem"
    self.trash=btn(h,"버리기",0,0,85,43,red,white,function() send("discard") end,16)
    self.flip=btn(h,"뒤집기",0,0,120,56,orange,ink,function() self:doFlip() end,20)
    for i=1,3 do
        local f=box(h,0,0,242,100,paper,13)
        f.Name="OrderTicket"..i;edge(f,crust,2)
        local band=box(f,10,8,6,23,teal,3)
        local t={f=f,band=band}
        t.title=label(f,"",22,4,145,30,17,ink,true)
        t.title.TextWrapped=false;t.title.TextScaled=true
        local limit=Instance.new("UITextSizeConstraint");limit.MaxTextSize=18;limit.MinTextSize=12;limit.Parent=t.title
        t.clockBase=box(f,169,6,65,26,teal,9)
        t.time=label(t.clockBase,"",0,0,65,26,16,white)
        for j=0,16 do box(f,11+13*j,36,8,1,rgb(203,157,109)) end
        t.thumb=box(f,8,36,56,56)
        t.info=label(f,"",69,39,166,46,14,muted,true)
        t.info.TextScaled=true
        local cap=Instance.new("UITextSizeConstraint");cap.MinTextSize=11;cap.MaxTextSize=15;cap.Parent=t.info
        t.bar=box(f,13,88,216,6,dim,3)
        t.fill=box(t.bar,0,0,216,6,teal,3)
        local hit=btn(f,"",0,0,242,100,nil,white,function()
            if self.data.phase=="play" and self.data.state.orders[i] then
                self.selected=self.data.state.orders[i].recipe;self:open("book")
            end
        end)
        hit.AutoButtonColor=false
        self.cards[i]=t
    end
    self.over=box(h,0,0,163,32,ink,10)
    self.overText=label(self.over,"",0,0,163,32,15,white)
    self.news=box(self.root,0,0,534,43,ink,14)
    self.news.Visible=false;self.news.ZIndex=12
    self.headline=label(self.news,"",10,3,514,37,18,orange)
    self.headline.TextScaled=true
    self:resize(Vector2.new(1280,720))
    self:resize(workspace.CurrentCamera.ViewportSize)
    self.hud.Visible=false
    return self
end
function UI:exitLayout(active)
    local wide=active and not self.touch
    local width=wide and 194 or 116
    self.exitKeys.Visible=wide
    self.exit.Text=wide and "" or active and "나가기" or "조리 시작"
    self.exit.Size=at(width,50)
    self.exit.Position=at(self.w-18-width,self.h-70)
    self.undo.Position=at(self.w-120-width,self.h-70)
end
function UI:resize(v)
    if v==self.lastSize or v.X<20 or v.Y<20 then return end
    self.lastSize=v
    local k=math.clamp(math.min(v.X/1160,v.Y/572),.64,1.65)
    if v.X<730 then k=math.min(k,v.X/814) end
    self.k=k;self.scale.Scale=k
    local w,h=math.floor(v.X/k),math.floor(v.Y/k);self.w=w;self.h=h
    for _,p in ipairs({self.root,self.hud,self.overlay,self.board,self.transitionLayer}) do p.Size=at(w,h) end
    local compact=w<1120
    self.news.Position=at((w-534)/2,h-149)
    self.score.Position=at(18,math.ceil(60/k))
    self.back.Position=at(18,math.ceil(60/k)+93)
    self.pages.Position=at(139,math.ceil(60/k)+93)
    self.duel.Position=at(18,math.ceil(60/k)+137)
    self.recipe.Position=at(18,h-70)
    self.settingsBtn.Position=at(138,h-70)
    local center=(w-544)/2-(compact and 0 or 36)
    -- Leave room for an undo button on 16:9 screens and for touch on narrow ones.
    self.guide.Position=at(center,h-(compact and 133 or 74))
    self.hint.Position=at((w-476)/2,h-(compact and 171 or 114))
    self.msg.Position=at((w-490)/2,h-(compact and 222 or 166))
    self:exitLayout(self.data and self.data.phase=="play" and self.data.state.cooks[self.uid]==true)
    self.supplyStatus.Position=at((w-352)/2,20)
    self.trash.Position=at(w-115,h-121)
    self.flip.Position=at(w-148,h-139)
    for i,t in ipairs(self.cards) do
        local nextRow=w<1060 and i==3
        t.f.Position=at(w-8-(nextRow and 1 or i)*252,nextRow and 124 or 18)
    end
    if self.data then self:draw() end
end
function UI:open(mode)
    if self:isTransition() then return end
    if mode~="equipment" then self.confirm=nil end
    self.modal=mode;self:draw()
end
function UI:toggle(mode)
    if self.modal==mode then self:open(nil)
    elseif not self.modal or self.modal=="book" or self.modal=="settings" then self:open(mode) end
end
function UI:notice(msg)
    if msg and msg~="" then self.msgText.Text=msg;self.messageUntil=os.clock()+2.05 end
end
function UI:update(data,notice)
    local old=self.data
    self.data=data
    if self.confirm and data.profile and old and old.profile and
        (data.profile.revision~=old.profile.revision or data.purchasePending) then self.confirm=nil end
    if not old or old.phase~=data.phase or old.room~=data.room then
        self.modal=nil;self.confirm=nil;self.messageUntil=0;self.selected=(data.state and data.state.orders[1] and data.state.orders[1].recipe) or 1
    end
    if data.tutorialReturn and data.phase=="end" then
        self:startTransition("success",data.tutorialReturn,3.4,data)
    elseif data.introUntil and data.phase=="play" and workspace:GetServerTimeNow()<data.introUntil then
        self:startTransition("intro",data.introUntil,3,data)
    elseif self.transition and (data.phase~="play" or self.transition.room~=data.room) and self.transition.kind~="success" then
        self.transition=nil;self.transitionLayer.Visible=false
    end
    if data.phase~="play" or not old or old.phase~=data.phase or old.room~=data.room then
        local stable=old and old.phase=="home" and data.phase=="home" and old.profile and data.profile
            and old.profile.status==data.profile.status and old.profile.revision==data.profile.revision
            and old.shopMessage==data.shopMessage and old.purchasePending==data.purchasePending and old.best==data.best
        if not stable or self.modal=="shops" or self.modal=="battle" then self:draw() end
    end
    if data.phase=="play" then
        self:notice(notice)
        local s=data.state
        self.back.Text=data.diff==0 and "거리로" or data.duel and "기권" or data.host and "영업 종료" or "거리로"
        self.pages.Visible=(s.pageCount or 1)>1
        if self.pages.Visible then self.pages.Text="주문  "..s.page.."/"..s.pageCount.."  ›" end
        self.duel.Visible=data.duel~=nil or s.players>1
        if data.duel then
            self.vs.Text=(data.side==1 and "블루" or "레드").." 팀   ·   상대 "..data.rival.." 점"
            self.duel.BackgroundColor3=data.side==1 and rgb(36,89,161) or red
        elseif s.players>1 then
            self.vs.Text="불판 "..(s.seats[self.uid] or 1).." / "..s.players.."   ·   대기 주문 "..(s.total or #s.orders).."건"
            self.duel.BackgroundColor3=teal
        end
        if old and old.room==data.room and old.state and s.missed>old.state.missed and not notice then
            self:notice("주문 시간 초과  ·  −"..((s.missed-old.state.missed)*G.modes[s.difficulty].miss).."점")
        end
        if old and old.room==data.room and old.state and (s.stage or 1)>(old.state.stage or 1) then
            self:notice("STAGE "..s.stage.."   ·   "..G.Operations.stages[s.stage])
        end
        local cook=s.cooks[self.uid]
        self:exitLayout(cook==true)
        self.undo.Visible=s.hands[self.uid]~=nil
        local held=s.hands[self.uid]
        self.undo.Text=held and held.kind=="PreparedBundle" and "보관" or held and held.kind=="RawBundle" and "반납" or "원위치"
        self.trash.Visible=self.undo.Visible and self.touch
        self.points.Text=data.diff==0 and "첫 주문" or s.score.." 점"
        self.combo.Text=data.diff==0 and "시간 무제한" or s.served.."개  ·  "..s.combo.."연속"
        for i,t in ipairs(self.cards) do
            local o=s.orders[i]
            t.f.Visible=o~=nil
            if o then
                local def=G.recipes[o.recipe]
                t.title.Text="#"..o.id.."  "..def.name..(o.quantity>1 and " ×"..o.left or "")
                t.title.TextSize=(o.quantity>1 or o.id>=100) and 16 or 19
                if t.recipe~=o.recipe then
                    t.thumb:ClearAllChildren();icon(t.thumb,o.recipe,0,0,56);t.recipe=o.recipe
                    local list={}
                    for j=2,#def.layers-1 do table.insert(list,G.names[def.layers[j]]) end
                    t.fillings=table.concat(list,"  ")
                end
                t.info.Text=(o.rider and "배달  " or "").."식빵×2  "..t.fillings
            end
        end
    end
end
function UI:isTransition()
    return self.transition~=nil and workspace:GetServerTimeNow()<self.transition.untilAt
end
function UI:startTransition(kind,untilAt,duration,data)
    local key=kind..":"..data.room..":"..untilAt
    if self.transitionKey==key then return end
    self.transitionKey=key
    self.modal=nil;self.drag=nil
    local layer=self.transitionLayer
    layer:ClearAllChildren();layer.Visible=true;layer.Active=true
    local shade=box(layer,0,0,self.w,self.h,ink)
    shade.Active=true;shade.ZIndex=31
    local capture=btn(shade,"",0,0,self.w,self.h,nil,white,function() end)
    capture.AutoButtonColor=false;capture.ZIndex=32
    local pane=box(layer,0,0,520,306,paper,24)
    pane.ZIndex=33
    local outline=Instance.new("UIStroke");outline.Color=orange;outline.Thickness=3;outline.Parent=pane
    local scale=Instance.new("UIScale");scale.Parent=pane
    local success=kind=="success"
    local color=success and teal or ({teal,orange,red})[data.diff] or teal
    local ribbon=box(pane,28,21,464,34,color,12)
    label(ribbon,success and "FIRST ORDER  /  COMPLETE" or data.duel and "BATTLE STUDIO   /   ON AIR" or "MORNING CLUB  /  OPENING",0,0,464,34,15,color==orange and ink or white)
    local title=label(pane,success and "성공!" or data.duel and "BLUE  VS  RED" or "출근 준비!",12,70,496,88,66,success and teal or ink)
    local name=({[0]="연습","쉬움","보통","어려움"})[data.diff] or "연습"
    local mode=data.duel and data.duel.." vs "..data.duel.." 배틀" or #data.names>1 and "협동 영업" or "싱글 영업"
    label(pane,success and "첫 햄치즈 토스트를 완성했어요!" or mode.."  /  "..name,20,165,480,39,22,ink)
    local sub=label(pane,success and "토스트 거리로 이동합니다" or data.duel and ((data.side==1 and "블루" or "레드").." 팀  ·  180초") or "주문을 준비하고 있어요",20,207,480,32,18,muted)
    if not success and data.state and data.state.equipment then
        local s=data.state
        label(pane,"불판 "..E.size("grill",s.level).."칸   ·   재료통 "..s.binCap.."개   ·   운반 "..s.bundle.."개",18,234,484,24,15,teal)
    end
    local progress=box(pane,35,266,450,11,dim,6)
    local fill=box(progress,0,0,450,11,color,6)
    local particles={}
    for i=1,28 do
        local f=box(layer,0,0,8+i%4*3,14+i%3*4,({orange,mint,teal,red,white})[i%5+1],3)
        f.ZIndex=34;f.Rotation=i*47%360
        particles[i]=f
    end
    self.transition={kind=kind,room=data.room,untilAt=untilAt,duration=duration,shade=shade,capture=capture,pane=pane,scale=scale,title=title,sub=sub,fill=fill,particles=particles}
    self:transitionStep(workspace:GetServerTimeNow())
end
function UI:transitionStep(now)
    local t=self.transition
    if not t then return end
    local remaining=t.untilAt-now
    if remaining<=0 then
        if t.kind=="intro" then self.supplySeen=true end
        self.transitionLayer.Visible=false;self.transition=nil;return
    end
    local progress=math.clamp(1-remaining/t.duration,0,1)
    local ease=1-(1-math.min(1,progress*7))^3
    local k=math.min(1,(self.w-28)/520,(self.h-28)/306)
    t.scale.Scale=k*(.88+.12*ease)
    t.pane.Position=at((self.w-520*t.scale.Scale)/2,(self.h-306*t.scale.Scale)/2+22*(1-ease))
    t.shade.Size=at(self.w,self.h);t.capture.Size=at(self.w,self.h)
    t.shade.BackgroundTransparency=.15+.20*math.clamp((.35-remaining)/.35,0,1)
    t.fill.Size=at(450*progress,11)
    if t.kind=="intro" then
        if not self.supplySeen and not self.data.duel then
            t.sub.Text=self.touch and "재료가 부족하면  ·  나가기 → 민트색 냉장고 → 손질대" or "재료 보충  ·  S로 나가기 → 민트색 냉장고 E → 손질대"
        end
        t.title.Text=remaining<=.55 and "START!" or tostring(math.ceil(remaining))
    else
        t.sub.Text="토스트 거리로 이동합니다  ·  "..math.ceil(remaining).."초"
    end
    for i,f in ipairs(t.particles) do
        local age=math.max(0,progress-(i%5)*.025)
        local a=i*2.39996
        local distance=(85+i%9*21)*math.min(1,age*2.4)
        f.Position=at(self.w/2+math.cos(a)*distance,self.h*.39+math.sin(a)*distance+age*age*150)
        f.Rotation=i*47+age*190;f.BackgroundTransparency=math.clamp((progress-.65)*2.85,0,1)
        f.Visible=t.kind=="success" or remaining<.65
    end
end
local function tally(entry,key)
    if not entry then return "—" end
    if key:sub(1,1)=="P" then return entry.score.."점" end
    local hot=(entry.streak or 0)>=2 and "  🔥"..entry.streak or ""
    return entry.score.."승"..hot
end
local groups={"BoardSolo","BoardTeam","BoardBattle"}
function UI:paintRanks(force)
    local street=workspace:FindFirstChild("MorningStreet")
    if not street then return end
    local index=math.floor(workspace:GetServerTimeNow()/12)
    if not force and index==self.lastBoard then return end
    self.lastBoard=index
    for j,name in ipairs(groups) do
        local group=street:FindFirstChild(name)
        local paperPart=group and group:FindFirstChild("Paper")
        if not paperPart then self.lastBoard=nil;continue end
        local pool={}
        for _,key in ipairs(Ranking.keys) do
            local category=key:sub(1,1)=="B" and 3 or key:sub(2,2)=="1" and 1 or 2
            if j==category and self.ranks[key] and #self.ranks[key]>0 then table.insert(pool,key) end
        end
        local key=#pool>0 and pool[1+index%#pool] or ({"P11","P21","B1"})[j]
        local rows=self.ranks[key] or self.emptyRows
        local gui=paperPart:FindFirstChild("Season")
        if not gui then
            gui=Instance.new("SurfaceGui");gui.Name="Season"
            gui.Face=j==3 and Enum.NormalId.Front or Enum.NormalId.Back
            gui.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize
            gui.CanvasSize=Vector2.new(1120,940);gui.LightInfluence=0
            gui.ZOffset=.08;gui.MaxDistance=120;gui.Parent=paperPart
        end
        local sheet=self.rankSheets[j]
        if not sheet or sheet.gui~=gui then
            gui:ClearAllChildren()
            sheet={gui=gui}
            self.rankSheets[j]=sheet
            local band=box(gui,24,14,1072,76,({teal,red,ink})[j],14)
            sheet.title=label(band,"",0,0,1072,76,42,white)
            for i=1,10 do
                local y=98+82*(i-1)
                label(gui,tostring(i),33,y,76,76,39,ink)
                local text=label(gui,"",131,y+11,709,54,42,ink,true)
                text.TextScaled=true;text.TextWrapped=false
                sheet[i]={name=text,value=label(gui,"",846,y,252,76,39,teal)}
            end
        end
        if sheet.rows~=rows or sheet.season~=self.season or sheet.key~=key then
            sheet.rows=rows;sheet.season=self.season;sheet.key=key
            sheet.title.Text="S"..self.season.."   ·   "..Ranking.title(key)
            for i=1,10 do
                local e=rows[i]
                sheet[i].name.Text=e and e.name or (i==1 and "첫 기록을 기다려요" or "—")
                sheet[i].name.TextColor3=e and ink or muted
                sheet[i].value.Text=tally(e,key)
            end
        end
    end
end
function UI:rankPacket(packet)
    if packet.season and packet.season~=self.season then
        self.season=packet.season;self.archive=false
    end
    if packet.previousSeason~=nil then self.previousSeason=packet.previousSeason end
    if packet.temporary~=nil then self.temporary=packet.temporary end
    if packet.status then self.rankStatus=packet.status end
    if packet.all then self.ranks=packet.all;self.studio=packet.studio end
    if packet.previous then self.previousRanks=packet.previous end
    if packet.key then
        if not packet.boardSeason or packet.boardSeason==self.season then self.ranks[packet.key]=packet.rows
        elseif packet.boardSeason==self.previousSeason then self.previousRanks[packet.key]=packet.rows end
    end
    if packet.note and (not packet.eventId or packet.eventId~=self.lastNews) then
        self.lastNews=packet.eventId
        self.headline.Text=packet.note
        self.newsUntil=os.clock()+4.5
    end
    if self.modal=="rankings" and not packet.note then self:draw() end
    self.lastBoard=nil
end
function UI:openRank(category)
    self.category=category
    self:open("rankings")
end
function UI:chooseBattle(size)
    self.duelSize=size
    self:open("battle")
end
local function symbol(parent,key,color)
    local tile=box(parent,12,12,82,82,color,15)
    if key=="grill" then
        box(tile,10,19,62,45,ink,7)
        for i=0,5 do box(tile,16+(i%3)*18,24+math.floor(i/3)*17,14,13,orange,3) end
        for i=0,2 do box(tile,19+i*18,62,8,8,white,4) end
    elseif key=="basket" then
        box(tile,12,27,58,36,ink,6)
        for i=0,2 do
            box(tile,17+i*17,25,14,24,({orange,mint,red})[i+1],4)
        end
        box(tile,8,47,66,6,paper,2)
    else
        box(tile,18,24,46,37,white,6)
        box(tile,34,24,14,37,orange,2)
        box(tile,10,57,62,9,ink,4)
        box(tile,26,17,30,8,ink,4)
    end
end
function UI:draw()
    self.drag=nil
    local d=self.data
    if not d then return end
    local mode=self.modal or d.phase
    if self.recipeSheet then
        if self.recipeSheet.w==self.w and self.recipeSheet.h==self.h then self.recipeSheet.layer.Parent=nil
        else self.recipeSheet.layer:Destroy();self.recipeSheet=nil end
    end
    self.overlay:ClearAllChildren()
    self.overlay.Visible=mode~="play";self.hud.Visible=mode=="play"
    self.board.Visible=mode=="play"
    if mode=="play" or mode=="end" and d.tutorialReturn then return end
    local w,h=self.w,self.h
    if self.podium and mode=="end" then
        local band=box(self.overlay,(w-530)/2,h-101,530,74,ink,18)
        label(band,"우승   /   "..self.podium,8,5,386,35,23,orange)
        label(band,"CHAMPIONS   ·   승리 세리머니",8,40,386,26,16,white)
        btn(band,"건너뛰기",398,16,122,42,paper,ink,function() if self.skipAward then self.skipAward() end end,16)
        return
    end
    if mode=="home" then
        btn(self.overlay,"매장 목록",w-158,22,138,49,paper,ink,function() self:open("shops") end)
        btn(self.overlay,self.touch and "설정" or "설정 [K]",w-270,22,102,49,paper,ink,function() self:toggle("settings") end,16)
        btn(self.overlay,self.touch and "레시피" or "레시피 [R]",w-398,22,118,49,paper,ink,function() self:toggle("book") end,16)
        btn(self.overlay,"순위표",w-513,22,105,49,orange,ink,function() self:openRank(self.category) end)
        if d.profile then
            local p=d.profile
            local where=w<1020 and 82 or 22
            local x=w<1020 and w-212 or w-717
            local text=p.status=="ready" and p.coins.." C" or p.status=="loading" and "불러오는 중" or "저장 확인"
            btn(self.overlay,"장비 상점   ·   "..text,x,where,194,49,teal,white,function() self:open("equipment") end,16)
        end
        return
    end
    if mode=="book" and self.recipeSheet then
        local b=self.recipeSheet
        b.layer.Parent=self.overlay
        for i,row in ipairs(b.rows) do row.BackgroundColor3=i==self.selected and rgb(255,225,146) or white end
        return
    end
    local holder=self.overlay
    if mode=="book" then
        holder=box(self.overlay,0,0,w,h)
        self.recipeSheet={layer=holder,rows={},w=w,h=h}
    end
    local shade=box(holder,0,0,w,h,ink)
    shade.BackgroundTransparency=.38;shade.Active=true
    local function dialog(pw,ph)
        local scale=math.min(1,(w-30)/pw,(h-56)/ph)
        local root=box(holder,(w-pw*scale)/2,(h-ph*scale)/2+10,pw,ph)
        local u=Instance.new("UIScale");u.Scale=scale;u.Parent=root
        return card(root,0,0,pw,ph)
    end
    local function close() self:open(nil) end
    local function home() self.send("home") end
    if mode=="equipment" and d.profile then
        local p=d.profile
        local f=dialog(678,594)
        label(f,"장비 상점",24,12,200,53,29,ink,true)
        checks(f,195,30,10,8,caramel)
        local wallet=box(f,305,17,234,43,ink,12)
        local coin=box(wallet,15,9,26,26,caramel,13)
        box(coin,0,-2,26,25,orange,13)
        label(coin,"C",0,-3,26,25,17,crust)
        label(wallet,p.coins.." C",41,0,183,43,22,orange)
        btn(f,"닫기",553,17,102,43,dim,ink,close)
        local storage=p.temporary and "임시 기록 · 서버가 종료되면 초기화" or "비공개 QA 저장"
        label(f,storage,25,62,626,28,15,muted,true)
        for i,key in ipairs(E.order) do
            local spec=E.catalog[key]
            local level=p.equipment[key]
            local price=spec.prices[level]
            local r=box(f,20,98+(i-1)*115,638,106,white,15)
            symbol(r,key,({mint,rgb(248,219,153),rgb(164,204,230)})[i])
            label(r,spec.name.."  Lv."..level,112,7,165,32,20,ink,true)
            for j=1,3 do box(r,283+25*j,19,21,8,j<=level and teal or dim,4) end
            local n=spec.sizes[level]
            label(r,n..spec.unit..(price and "   →   "..spec.sizes[level+1]..spec.unit or "   ·   최고 단계"),112,36,310,32,19,teal,true)
            label(r,spec.hint,112,68,337,27,14,muted,true)
            local can=price and p.coins>=price and p.status=="ready" and not d.purchasePending
            if can then
                btn(r,price.." C  강화",456,25,166,56,teal,white,function()
                    self.confirm=key;self:draw()
                end,18)
            else
                local cap=price and (d.purchasePending and "처리 중…" or price.." C 필요") or "MAX"
                label(box(r,456,25,166,56,dim,12),cap,3,0,160,56,17,muted)
            end
        end
        local status=p.status~="ready" and (p.status=="loading" and "프로필 불러오는 중…" or "저장 확인 실패 · 구매 잠김") or d.shopMessage or "구매한 장비는 다음 영업부터 자동 장착돼요"
        label(f,status,24,444,630,33,17,p.status=="ready" and teal or red,true)
        label(f,"정산 "..p.shifts.."회    ·    최고 단계 "..p.bestStage.."    ·    배틀 "..p.wins.."승",24,482,412,34,16,ink,true)
        label(f,"누적 수입 "..p.earned.." C    /    지출 "..p.spent.." C",24,516,422,33,15,muted,true)
        if p.status~="ready" and p.status~="loading" then
            btn(f,"다시 불러오기",455,490,197,47,orange,ink,function() self.send("reloadProfile") end,16)
        elseif p.practice and not d.purchasePending and p.status=="ready" then
            btn(f,"연습 코인 +"..E.testCoins,455,490,197,47,orange,ink,function() self.send("practice") end,16)
        end
        label(f,"협동에서는 항목별 최고 장비를 팀 전체가 사용해요",20,550,638,30,15,muted)
        if self.confirm then
            local key=self.confirm
            local tier=p.equipment[key]+1
            local spec=E.catalog[key]
            local price=spec.prices[tier-1]
            if not price then self.confirm=nil;return end
            local cover=box(f,0,0,678,594,ink,18);cover.BackgroundTransparency=.25;cover.Active=true
            local a=box(cover,104,158,470,278,paper,18)
            label(a,spec.name.." Lv."..tier.." 강화",20,19,430,49,26,ink)
            label(a,spec.sizes[tier-1]..spec.unit.."  →  "..spec.sizes[tier]..spec.unit,20,67,430,44,24,teal)
            label(a,price.." C 사용  ·  구매 후 "..(p.coins-price).." C",20,118,430,37,18,ink)
            label(a,"다음 영업부터 적용",20,151,430,32,15,muted)
            btn(a,"취소",20,201,184,55,dim,ink,function() self.confirm=nil;self:draw() end)
            btn(a,"구매 확정",216,201,234,55,teal,white,function()
                if self.confirm~=key then return end
                self.confirm=nil;self:draw();self.send("purchase",key..":"..tier)
            end)
        end
    elseif mode=="rankings" then
        local f=dialog(680,660)
        label(f,"명예의 전당   /   TOP 10",25,12,525,52,26,ink,true)
        btn(f,"닫기",567,15,92,42,ink,white,close)
        local cat=self.category
        for i,title in ipairs({"싱글","협동","배틀"}) do
            btn(f,title,22+(i-1)*215,67,206,47,i==cat and teal or dim,i==cat and white or ink,function() self:openRank(i) end)
        end
        local function filter(field,titles,x,width,start)
            for i,title in ipairs(titles) do
                local n=i+start
                btn(f,title,x+width*(i-1),124,width-7,39,self[field]==n and orange or white,ink,function() self[field]=n;self:draw() end,16)
            end
        end
        if cat==2 then filter("party",{"2인","3인","4인"},22,95,1) end
        if cat==3 then filter("duelFilter",{"1 vs 1","2 vs 2"},22,322,0)
        else filter("tier",{"쉬움","보통","어려움"},cat==2 and 320 or 22,cat==2 and 115 or 215,0) end
        local key=cat==3 and "B"..self.duelFilter or "P"..(cat==2 and self.party or 1)..self.tier
        local rows=(self.archive and self.previousRanks or self.ranks)[key] or {}
        for i=1,10 do
            local e=rows[i]
            local row=box(f,22,177+(i-1)*38,636,35,i==1 and rgb(255,226,157) or white,8)
            label(row,tostring(i),2,0,46,35,18,i<=3 and red or muted)
            local nm=label(row,e and e.name or i==1 and "아직 등록된 기록이 없어요" or "—",54,4,428,27,18,e and ink or muted,true)
            nm.TextScaled=true;nm.TextWrapped=false
            local limit=Instance.new("UITextSizeConstraint");limit.MaxTextSize=18;limit.Parent=nm
            label(row,tally(e,key),488,0,146,35,17,teal)
        end
        local season=self.archive and self.previousSeason or self.season
        local status=(self.temporary or self.studio) and "임시 기록" or self.rankStatus=="stale" and "갱신 지연" or "전체 서버"
        label(f,"SEASON "..season.."   /   "..status.."   ·   "..Ranking.title(key),12,558,656,32,15,muted)
        btn(f,"현재 시즌",22,602,194,40,not self.archive and teal or dim,not self.archive and white or ink,function() self.archive=false;self:draw() end,16)
        if self.previousSeason>0 then
            btn(f,"이전 시즌",227,602,194,40,self.archive and teal or dim,self.archive and white or ink,function() self.archive=true;self:draw() end,16)
        end
        if self.studio and d.phase=="home" then
            btn(f,"시즌 전환 테스트",432,602,226,40,orange,ink,function() self.send("seasonTest") end,15)
        end
    elseif mode=="shops" then
        local f=dialog(570,552)
        label(f,"M O R N I N G    C L U B",32,23,490,24,15,red,true)
        label(f,"TOAST RUSH",29,45,414,67,49,ink,true)
        btn(f,"닫기",441,25,102,49,ink,white,close)
        label(f,"시간 무제한   ·   주문별 제한 시간 안에 전달하세요",34,116,505,32,17,muted,true)
        for i,txt in ipairs({"쉬움","보통","어려움"}) do
            local y=157+(i-1)*76
            local band=box(f,26,y,518,68,white,12)
            label(band,txt,16,5,146,32,22,ink,true)
            label(band,({"메뉴 3종","메뉴 6종","메뉴 8종"})[i],16,34,138,24,15,muted,true)
            btn(band,"혼자 시작",152,10,148,48,i==1 and orange or dim,ink,function() self.send("solo",tostring(i)) end)
            btn(band,"협동 2~4인  ·  "..(d.q[i] or 0).."/4",310,10,198,48,teal,white,function() self.send("team",tostring(i)) end)
        end
        btn(f,"첫 주문 연습",27,404,178,52,ink,white,function() self.send("solo","0") end)
        label(f,"내 최고 기록   "..d.best.." 점",207,404,327,52,17,muted)
        btn(f,"1 vs 1   배틀",27,470,251,53,rgb(36,89,161),white,function() self:chooseBattle(1) end)
        btn(f,"2 vs 2   배틀",292,470,251,53,red,white,function() self:chooseBattle(2) end)
    elseif mode=="battle" then
        local f=dialog(504,410)
        local n=self.duelSize
        label(f,n.." vs "..n.."   배틀",25,20,320,47,28,ink,true)
        btn(f,"닫기",384,23,95,44,ink,white,close)
        label(f,"3분 동안 같은 주문으로 경쟁해요. 더 높은 점수가 승리!",22,74,460,43,16,muted)
        for i,name in ipairs({"쉬움","보통","어려움"}) do
            local text=name.."    ·    기본 "..G.modes[i].patience.."초"
            btn(f,text,26,121+(i-1)*68,452,58,({teal,orange,red})[i],i==2 and ink or white,
                function() self.send("battle",tostring(n)..i) end)
        end
        label(f,"같은 서버에서 "..(n*2).."명이 모이면 시작해요",22,339,460,42,17,muted)
    elseif mode=="queue" then
        local f=dialog(480,375)
        label(f,d.duel and d.duel.." vs "..d.duel.."  배틀 대기" or "같이 일할 동료를 기다려요",15,27,450,46,26)
        label(f,({"쉬움","보통","어려움"})[d.diff].."   /   "..#d.names.."명 입장",10,80,460,36,18,teal)
        label(f,table.concat(d.names,"   ·   "),26,122,428,80,20,ink)
        local enough=#d.names>=(d.minimum or 2)
        self.countLabel=label(f,d.duel and "인원이 모이면 자동으로 시작해요" or not enough and "최소 2명이 모여야 시작할 수 있어요" or d.host and "영업 시작을 누르면 출발해요" or "방장이 영업을 시작할 수 있어요",10,208,460,40,17,muted)
        btn(f,"돌아가기",24,280,155,56,dim,ink,home)
        if d.duel then label(f,#d.names.." / "..d.limit.." 명",190,280,266,56,19,teal)
        elseif d.host and enough then btn(f,"영업 시작",190,280,266,56,orange,ink,function() self.send("start") end)
        elseif d.host then label(f,"시작 대기 · "..#d.names.."/2명",190,280,266,56,18,muted)
        else label(f,"2~4인 협동",190,280,266,56,18,teal) end
    elseif mode=="end" then
        local state=d.state
        local res=d.result
        local s=res and res.teams[d.side or 1] or state
        local f=dialog(576,d.payout and 644 or 564)
        local title=state.forced and "평판 소진 · 영업 종료" or "오늘의 영업 마감"
        local victory=false
        local tie=false
        if d.duel then
            local won=res and res.winner==d.side or not res and (d.forfeit and d.forfeit~=d.side or not d.forfeit and state.score>d.rival)
            tie=res and res.winner==0 or not res and not d.forfeit and state.score==d.rival
            victory=won==true
            title=d.forfeit and (d.forfeit==d.side and "기권패" or "상대 기권승") or tie and "무승부" or won and "배틀 승리" or "배틀 패배"
        end
        local ribbon=box(f,18,16,540,48,(victory or not d.duel and not state.forced) and teal or tie and muted or red,12)
        label(ribbon,title,5,0,530,48,27,white)
        local grade=box(f,24,81,110,100,orange,22)
        label(grade,s.grade,0,4,110,92,65,ink)
        label(f,"최종 점수",150,78,402,28,17,muted,true)
        local points=label(f,s.score.." 점",150,105,402,58,43,red,true);points.TextScaled=true
        label(f,d.duel and "상대 팀 "..d.rival.." 점  ·  차이 "..math.abs(s.score-d.rival).." 점" or d.newBest and "개인 영업 신기록!" or "내 최고 기록 "..d.best.." 점",150,160,402,28,16,teal,true)
        local stats={{"정상 납품",s.served.."개"},{"완료 주문",(s.completed or 0).."건"},{"오배송",s.wrong.."건"},{"만료",s.missed.."건"},
            {"최고 콤보",s.bestCombo.."연속"},{"도달 단계","STAGE "..(s.stage or 1)},{"영업 시간",seconds(s.elapsed or ((state.closed or state.started)-state.started))},{"최고 점수",(s.peak or s.score).."점"}}
        for i,pair in ipairs(stats) do
            local row=box(f,24+((i-1)%2)*266,202+math.floor((i-1)/2)*54,258,48,white,9)
            label(row,pair[1],8,1,126,46,16,muted,true)
            local val=label(row,pair[2],130,1,120,46,19,ink);val.TextScaled=true
        end
        local status=d.recordStatus=="recorded" and (d.temporary and "임시 순위 반영 완료" or "순위 반영 완료")
            or d.recordStatus=="failed" and "순위 반영 실패 · 결과는 유지됩니다"
            or d.recordStatus=="pending" and "순위 반영 중…" or "순위 미반영"
        label(f,(res and "SEASON "..res.season.."  ·  " or "")..status,20,430,536,42,17,d.recordStatus=="failed" and red or muted)
        local buttonY=486
        if d.payout then
            local r=d.payout
            local detail="판매 "..r.sales.."  +  단계 "..r.stage.."  +  배틀 "..r.bonus.."   /   "..r.count.."명"
            local paid=d.payoutStatus=="paid"
            local title=paid and "+"..r.amount.." C   ·   보유 "..(d.profile and d.profile.coins or 0).." C"
                or d.payoutStatus=="failed" and "지급 실패" or d.payoutStatus=="retry" and "저장 재시도 중…"
                or d.payoutStatus=="pending" and "정산 중…" or not r.active and "활동 기록 없음 · 0 C" or "정상 납품 없음 · 0 C"
            local band2=box(f,22,476,532,74,ink,12)
            label(band2,title,8,3,516,36,21,orange)
            label(band2,detail,8,39,516,28,16,white)
            buttonY=566
        end
        btn(f,"거리로",24,buttonY,210,56,dim,ink,home)
        btn(f,d.duel and "다시 도전" or (res and res.players or #d.names)>1 and "함께 다시" or "다시 출근",246,buttonY,306,56,teal,white,function()
            if d.duel then self.send("battle",tostring(d.duel)..d.diff);return end
            self.send((res and res.players or #d.names)>1 and "team" or "solo",tostring(math.max(1,d.diff)))
        end)
    elseif mode=="book" then
        local f=dialog(994,572)
        label(f,self.touch and "레시피 북" or "레시피 북 [R]",27,15,291,56,27,ink,true)
        label(f,"빵과 고기, 계란은 양면을 구워요. 속재료 순서는 자유예요.",250,22,602,40,17,muted,true)
        btn(f,"닫기",878,19,96,42,ink,white,close)
        for i,recipe in ipairs(G.recipes) do
            local row=box(f,22+((i-1)%2)*480,80+math.floor((i-1)/2)*105,470,96,i==self.selected and rgb(255,225,146) or white,12)
            self.recipeSheet.rows[i]=row
            icon(row,i,8,4,88)
            label(row,recipe.name.."   ·   "..recipe.price.."점",109,9,350,28,20,ink,true)
            local sequence=Coach.list(G,i," › ")
            if #recipe.layers>=8 then
                local half=math.ceil(#recipe.layers/2)
                local names={}
                for j,k in ipairs(recipe.layers) do names[j]=G.names[k] end
                sequence=table.concat(names," › ",1,half).."\n"..table.concat(names," › ",half+1)
            end
            label(row,sequence,109,36,351,52,16,muted,true)
        end
        label(f,"한 면 기준   식빵 3초     계란 4초     햄 3초     베이컨 3.5초       /       영업 시간은 계속 흘러요",15,507,964,50,17,teal)
    elseif mode=="quit" then
        local f=dialog(452,225)
        local finish=d.host and not d.duel
        label(f,d.duel and "배틀에서 기권할까요?" or finish and "영업을 마감할까요?" or "거리로 돌아갈까요?",18,23,416,48,25)
        label(f,d.duel and "팀 전체가 기권패로 처리됩니다." or finish and "팀 전체의 점수를 정산합니다." or "동료들은 계속 영업할 수 있어요.",18,79,416,40,17,muted)
        btn(f,finish and "점수 정산" or d.duel and "기권" or "거리로",25,145,190,54,red,white,function() self.send(finish and "finish" or "home") end)
        btn(f,"계속하기",227,145,200,54,teal,white,close)
    elseif mode=="settings" then
        local opt=self.settings
        local f=dialog(570,536)
        label(f,"v0.8.0-p1",316,20,118,47,16,muted)
        label(f,self.touch and "환경 설정" or "환경 설정 [K]",28,17,360,53,29,ink,true)
        btn(f,"닫기",442,22,100,43,ink,white,close)
        local function volume(key,title,y)
            label(f,title,28,y,120,44,19,ink,true)
            local track=box(f,156,y,305,44,nil,nil,"TextButton")
            track.Text="";track.Name="Volume_"..key;track.AutoButtonColor=false
            box(track,0,18,305,8,dim,4)
            local fill=box(track,0,18,305,8,teal,4)
            local knob=box(track,0,10,24,24,teal,12)
            box(knob,6,6,12,12,white,6)
            local value=label(f,"",471,y,80,44,18,ink)
            local function apply(x)
                if x then opt[key]=math.clamp(math.floor((x-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X)*100+.5),0,100)/100 end
                fill.Size=at(305*opt[key],8)
                knob.Position=at(305*opt[key]-12,10)
                value.Text=math.floor(opt[key]*100+.5).."%"
            end
            apply()
            track.InputBegan:Connect(function(input)
                local t=input.UserInputType
                if t==Enum.UserInputType.MouseButton1 or t==Enum.UserInputType.Touch then
                    self.drag={apply=apply,touch=t==Enum.UserInputType.Touch and input or nil}
                    apply(input.Position.X)
                end
            end)
        end
        volume("music","배경 음악",79)
        volume("effects","효과음",132)
        local function option(key,title,x)
            label(f,title,x,189,153,48,17,ink,true)
            local control=btn(f,opt[key] and "켜짐" or "꺼짐",x+156,191,88,44,opt[key] and teal or muted,white,function()
                opt[key]=not opt[key]
                if key=="shadows" then Lighting.GlobalShadows=opt[key] end
                self:draw()
            end,16)
            control.Name="Option_"..key
        end
        option("help","다음 행동 안내",28)
        option("shadows","실시간 그림자",298)
        local function slider(key,title,y,step,lo,hi)
            label(f,title,28,y,210,48,19,ink,true)
            local function change(n) opt[key]=math.clamp(opt[key]+n,lo,hi);self:draw() end
            btn(f,"−",304,y,48,48,dim,ink,function() change(-step) end)
            label(f,string.format("%.1f",opt[key]),355,y,104,48,20)
            btn(f,"+",466,y,48,48,orange,ink,function() change(step) end)
        end
        slider("sensitivity","조리 시점 감도",247,.2,.4,2.4)
        slider("light","화면 밝기",305,.2,-.6,.8)
        local keys=box(f,25,373,520,140,white,14)
        local line=Instance.new("UIStroke");line.Color=teal;line.Thickness=1.6;line.Parent=keys
        label(keys,"조작법",16,7,480,32,18,teal,true)
        local rows=self.touch and {"탭   집기 · 놓기 · 전달","드래그   조리 시점 회전","뒤집기 / 나가기   화면 버튼"} or
            {"클릭   집기 · 놓기 · 전달      E   조리 시작 · 뒤집기","우클릭 드래그  시점    휠  확대    S / Backspace  나가기","Q 폐기     V 1·3인칭     R 레시피     K 설정"}
        for i,str in ipairs(rows) do label(keys,str,16,37+(i-1)*30,492,30,16,ink,true) end
    end
end
local heatNames={raw="굽는 중",flip="E 뒤집기",ready="완성",burnt="탔어요"}
local function marker(holder,width)
    local f=box(holder,0,0,width,29,ink,10)
    local txt=label(f,"",2,0,width-4,28,15,white)
    local line=box(f,5,24,width-10,4,orange,2)
    return {f=f,text=txt,line=line}
end
function UI:pin(name,pos,txt,c,tc,fill,width)
    local mark=self.marks[name]
    if not mark then
        mark=marker(self.board,width);self.marks[name]=mark
    end
    mark.last=self.pinEpoch
    local p,seen=workspace.CurrentCamera:WorldToViewportPoint(pos)
    if mark.f.Visible~=seen then mark.f.Visible=seen end
    if seen then
        local x,y=p.X/self.k-width/2,p.Y/self.k-14
        if name=="next" and x<266 and y<math.ceil(60/self.k)+64 then
            y=math.ceil(60/self.k)+64
            if x<136 then x=136 end
        end
        if name:match("^Cold_")==nil then
            x=math.floor(x+.5);y=math.floor(y+.5)
            if mark.x~=x or mark.y~=y then mark.x=x;mark.y=y;mark.f.Position=at(x,y) end
        end
        mark.f.BackgroundColor3=c;mark.text.Text=txt;mark.text.TextColor3=tc
        mark.line.Visible=fill~=nil
        if fill then
            local px=math.floor(math.clamp(fill,0,1)*(width-10))
            if mark.px~=px then mark.px=px;mark.line.Size=at(px,4) end
        end
    end
end
function UI:pinTarget(pos)
    if not self.board.Visible or self.modal then return nil end
    for name,m in pairs(self.marks) do
        if m.f.Visible then
            local x=pos.X/self.k-m.f.Position.X.Offset
            local y=pos.Y/self.k-m.f.Position.Y.Offset
            if x>=0 and x<=m.f.Size.X.Offset and y>=0 and y<=m.f.Size.Y.Offset then
                if name=="next" then return self.nextKey end
                if name=="counter" then return "Enter" end
                if name=="prep" then return "Prep" end
                return name
            end
        end
    end
    return nil
end
function UI:step(now,hover,pointer,view)
    local prior=self.pinEpoch
    self:refresh(now,hover,pointer,view)
    if prior~=self.pinEpoch then
        for _,m in pairs(self.marks) do
            if m.last~=self.pinEpoch and m.f.Visible then m.f.Visible=false end
        end
    end
end
function UI:refresh(now,hover,pointer,view)
    local d=self.data
    if not d then return end
    if d.phase=="queue" and d.countdown and self.countLabel and self.countLabel.Parent then
        self.countLabel.Text=math.max(0,math.ceil(d.countdown-now)).."초 후 영업을 시작해요"
    end
    if d.phase~="play" or self.modal or self:isTransition() then return end
    local s=d.state
    local practice=s.difficulty==0
    local cook=s.cooks[self.uid];local item=s.hands[self.uid]
    local mode=s.mode[self.uid]
    local job=s.places.Prep
    local carrying=G.Supply.hand(item)
    local near=self.near or ""
    if not cook then
        self.exit.Text=near=="Fridge" and "냉장고" or near=="Prep" and "손질 시작" or "조리 시작"
    end
    local suggest,hint=Coach.hint(G,s,self.uid,now)
    self.nextKey=suggest
    local help=mode~=nil or carrying or self.settings.help and (practice or s.served==0 or item~=nil or suggest=="Prep" or not suggest and hint:find("소진"))
    self.supplyStatus.Visible=mode~=nil
    self.score.Visible=not mode
    self.duel.Visible=not mode and (d.duel~=nil or s.players>1)
    self.pages.Visible=not mode and (s.pageCount or 1)>1
    self.back.Visible=not mode
    if mode=="Fridge" then
        self.msg.Position=at((self.w-490)/2,62)
    else
        self.msg.Position=at((self.w-490)/2,self.h-(self.w<1120 and 222 or 166))
    end
    for i,card in ipairs(self.cards) do card.f.Visible=not mode and s.orders[i]~=nil end
    if mode then
        local deadline
        for _,o in ipairs(s.orders) do deadline=math.min(deadline or o.expires,o.expires) end
        self.statusText.Text=(mode=="Fridge" and "냉장고" or "손질대").."    /    "..(practice and "연습 중" or
            deadline and "현재 페이지  ·  "..#s.orders.."건  ·  "..seconds(deadline-now) or "주문 대기")
    end
    local _,rushStage,progress,nextStage=G.Operations.phase(s,now)
    self.apron.Visible=practice
    self.stageStrip.Visible=not practice
    local filled=math.floor(220*progress)
    if self.lastStageWidth~=filled then self.lastStageWidth=filled;self.stageFill.Size=at(filled,24) end
    self.stageFill.BackgroundColor3=rushStage>=3 and red or teal
    self.stageText.Text="STAGE "..rushStage.."  ·  "..(rushStage==4 and "최대 혼잡" or "다음 "..seconds(nextStage))
    self.clock.Text=practice and "연습" or s.ends and seconds(s.ends-now) or "평판 "..s.reputation
    self.clock.TextSize=practice and 23 or s.ends and 22 or 17
    if s.ends and s.ends-now<=30 then
        self.combo.Text="FINAL RUSH"
        self.combo.TextColor3=orange
    else self.combo.TextColor3=mint;self.combo.Text=practice and "시간 무제한" or s.served.."개  ·  "..s.combo.."연속" end
    self.clock.TextColor3=((s.ends and (s.ends-now)<=30) or s.reputation<=25) and rgb(255,132,98) or orange
    self.msg.Visible=os.clock()<self.messageUntil and not (mode=="Fridge" and self.msgText.Text=="")
    self.held.TextSize=carrying and 14 or item and item.recipe and 13 or 16
    self.held.Text=item and Coach.title(G,item) or mode=="Fridge" and "재료 선택" or mode=="Prep" and "손질대" or cook and "조리 중" or "이동 중"
    self.tip.Text=if help then hint elseif cook then (self.touch and "재료 탭  →  놓을 곳 탭" or "클릭  집기·놓기     E  뒤집기     Q  폐기") else hint
    if self.touch then
        self.tip.Text=self.tip.Text:gsub("클릭","탭"):gsub("E로 뒤집으세요","뒤집기 버튼을 누르세요"):gsub("E로 다시 조리하세요","조리 시작을 누르세요"):gsub("Q로","버리기 버튼으로")
    end
    if not mode and not carrying and #s.orders==0 and s.battle and s.ends then
        self.tip.Text=s.arrival<s.ends and "다음 주문까지 "..math.max(0,math.ceil(s.arrival-now)).."초" or "마지막 주문 완료"
    end
    self.hint.Visible=false
    for i,o in ipairs(s.orders) do
        local t=self.cards[i]
        local remain=o.expires-now
        local bar=remain<15 and red or teal
        t.time.Text=practice and "연습" or seconds(remain)
        if t.barColor~=bar then
            t.clockBase.BackgroundColor3=bar;t.band.BackgroundColor3=bar;t.fill.BackgroundColor3=bar;t.barColor=bar
        end
        local width=practice and 216 or math.floor(216*math.clamp(remain/(o.expires-o.created),0,1))
        if t.fillWidth~=width then t.fillWidth=width;t.fill.Size=at(width,6) end
    end
    self.flip.Visible=false
    self.over.Visible=false
    self.pinEpoch+=1
    if mode=="Fridge" then
        for i,k in ipairs(G.ingredients) do
            local key="Cold_"..k
            local slot=view:at(key).Position
            local n=s.bins[k]
            local restock=s.supply.shelves[k]
            local saved=s.reserve[k] or 0
            local caption=G.names[k].."  "..n.."/"..(s.binCap or G.binCap)
            if restock then caption=G.names[k].."  충전 중"
            elseif saved>0 then caption=G.names[k].."  보관 "..saved end
            local color=restock and muted or hover==key and orange or saved>0 and teal or n<=2 and red or ink
            self:pin(key,slot+Vector3.new(0,.56,0),caption,color,color==orange and ink or white,n/(s.binCap or G.binCap),145)
            local f=self.marks[key].f
            local x=math.min(self.w*.5-82,self.h*.17+83)
            local y=self.h*(.244+.161*math.floor((i-1)/2))
            f.Position=at(self.w*.5+(i%2==1 and -x or x)-72, y-14)
        end
        return
    elseif mode=="Prep" then
        local cap,ratio="재료 놓기",nil
        if job then
            if job.kind=="PrepJob" then
                ratio=math.clamp((now-job.started)/(job.readyAt-job.started),0,1)
                local process=G.Supply.process[job.ingredient]
                cap=process[ratio<.45 and 2 or 3].."  "..string.format("%.1f초",math.max(0,job.readyAt-now))
            else cap=job.kind=="RawBundle" and "클릭  ·  손질 시작" or "완료  ·  "..G.names[job.ingredient].." ×"..job.units end
        elseif not item then cap="비어 있는 도마" end
        if self.touch then cap=cap:gsub("클릭","탭") end
        self:pin("prep",view:at("Prep").Position+Vector3.new(0,.93,-.52),cap,teal,white,ratio,184)
        return
    elseif cook then
        local focus=s.places[hover]
        local function above(k,adj) return view:at(k).Position+Vector3.new(0,view:height(k)+adj,0) end
        local canFlip
        for i=1,12 do
            local key="Hot_"..i;local v=s.places[key]
            if v then
                local stage,a=G.status(v,now)
                local c=stage=="ready" and teal or stage=="flip" and orange or stage=="burnt" and red or ink
                local text=heatNames[stage]
                if stage=="flip" and self.touch then text="뒤집기" end
                if stage=="raw" then text=(v.side==1 and "앞 " or "뒤 ")..math.ceil(G.times[v.kind]-a).."초" end
                local left=G.times[v.kind]+(v.burn or G.burn)-a
                if (stage=="flip" or stage=="ready") and left<=(s.difficulty==3 and 2 or G.warning) then
                    c=red
                    text=(stage=="flip" and (self.touch and "뒤집기 " or "E ") or "꺼내기 ")..math.max(1,math.ceil(left)).."초"
                end
                if stage=="burnt" and not item and not self.msg.Visible then
                    self.tip.Text=self.touch and "탄 재료를 탭하고 버리기 버튼을 누르세요" or "탄 재료를 클릭하고 Q로 버리세요"
                end
                if stage=="flip" then canFlip=canFlip or key end
                local width=self.w<1000 and 70 or 82
                self:pin(key,above(key,.03)+Vector3.new(0,0,.53),text,c,stage=="flip" and ink or white,
                    stage=="raw" and a/G.times[v.kind] or nil,width)
            end
        end
        if not item and (canFlip or (focus and hover:match("^Hot"))) then
            self.flipKey=focus and hover:match("^Hot") and G.status(focus,now)=="flip" and hover or canFlip or hover
            self.flip.Visible=self.touch
        end
        if help and suggest and not (s.places[suggest] and suggest:match("^Hot")) then
            local t=(suggest:match("^Bin_(%w+)"))
            local desc=t and G.names[t] or suggest:match("^Pass") and (item and "포장" or "집기") or
                suggest:match("^Board") and (item and "조립" or "집기") or suggest=="Waste" and "폐기" or suggest=="Prep" and "보충" or "놓기"
            local pos=above(suggest,.36+.06*math.sin(now*5))
            if suggest:match("^Bin") then pos+=Vector3.new(0,.17,-.42) end
            if not carrying then self:pin("next",pos,"▼ "..desc,orange,ink,nil,88) end
        end
        if job or item and item.kind=="RawBundle" then
            local txt=job and (job.kind=="PrepJob" and "손질 중" or job.kind=="PreparedBundle" and "회수 가능" or "손질 시작") or "재료 놓기"
            self:pin("prep",above("Prep",.28),txt,teal,white,nil,184)
        end
        for _,k in ipairs(G.ingredients) do
            local n=s.bins[k]
            local target=carrying and item.kind=="PreparedBundle" and item.ingredient==k
            if target or n<=2 then
                local key="Bin_"..k
                local tag=target and G.names[k].." "..n.."/"..(s.binCap or G.binCap) or G.names[k].." "..n
                self:pin(key,above(key,.29),tag,target and teal or red,white,n/(s.binCap or G.binCap),92)
            end
        end
        if hover and not self.touch and hover~="Enter" then
            local k=hover:match("^Bin_(%w+)")
            local txt
            if k then txt=G.names[k].."   "..s.bins[k].." / "..(s.binCap or G.binCap)
            elseif not G.active(s,hover) then txt="첫 주문 후 열려요"
            elseif hover=="Prep" then txt="재료 손질대"
            elseif hover=="Waste" then txt="폐기함"
            elseif focus and not hover:match("^Hot_") then txt=Coach.title(G,focus)
            elseif hover:match("^Board") then txt="조립 도마"
            elseif hover:match("^Pass") then txt="포장지" end
            if txt then
                self.over.Visible=true;self.overText.Text=txt
                self.over.Position=at(math.clamp(pointer.X/self.k+16,4,self.w-167),math.clamp(pointer.Y/self.k-39,3,self.h-36))
            end
            if focus and focus.layers then
                local names={}
                for i,kind in ipairs(focus.layers) do
                    if i>8 then table.insert(names,"+"..(#focus.layers-8));break end
                    local q=focus.qualities[i]
                    table.insert(names,(q=="burnt" and "탄 " or (q=="raw" or q=="flip") and "덜 익은 " or "")..G.names[kind])
                end
                self.hintText.Text=utf8.len(table.concat(names," · "))>35 and #focus.layers.."층  ·  "..table.concat(names," · ",1,4).." …" or table.concat(names," · ");self.hint.Visible=true
            end
        end
        if not self.hint.Visible and item and not carrying and not self.touch then
            self.hintText.Text="다시 클릭해 놓기    /    원위치 버튼    /    Q 폐기";self.hint.Visible=true
        elseif not self.hint.Visible and practice and not self.touch then
            self.hintText.Text="클릭 집기·놓기    /    E 뒤집기    /    우클릭 시점    /    휠 확대";self.hint.Visible=true
        end
    else
        for i,o in ipairs(s.orders) do
            local key="Guest_"..i
            local good=item and item.kind=="Parcel"
            self:pin(key,view:at(key).Position+Vector3.new(0,6.13,0),"#"..o.id.."  "..(good and "전달 · "..G.recipes[o.recipe].name or G.recipes[o.recipe].name),good and orange or ink,good and ink or white,nil,149)
        end
        local pick=self.pinLanes or {Fridge=1,Prep=1,Enter=1}
        local function pos(key,x,y,z)
            local a=Layout.station(s.players,pick[key])
            return Vector3.new((s.base or view.origin)+a.x+x,y,a.z+z)
        end
        if not item then
            self:pin("Fridge",pos("Fridge",11,5.81,.38),self.touch and "냉장고" or near=="Fridge" and "E  냉장고" or "냉장고",teal,white,nil,127)
        end
        local work=job
        for _,other in ipairs(s.other or {}) do
            if other.i==pick.Prep then work=other.places.Prep end
        end
        if work or item and item.kind=="RawBundle" then
            self:pin("prep",pos("Prep",6.06,4.46,1.13),work and (work.kind=="PreparedBundle" and "손질 완료" or "손질대") or (self.touch and "손질대  ·  탭" or "손질대  ·  클릭"),teal,white,nil,184)
        end
        if not item or item.kind=="PreparedBundle" then
            self:pin("counter",pos("Enter",-1.72,4.36,1.13),self.touch and "조리 시작" or "E  조리 시작",orange,ink,nil,124)
        end
    end
end
function UI:doFlip()
    if self.flipKey then self.send("flip",self.flipKey) end
end
return UI
