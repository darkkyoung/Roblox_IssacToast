
-- TRBENCH1. Identical, Studio-only instrumentation appended to Main in both test copies.
if Run:IsStudio() then
    task.spawn(function()
        local stats=game:GetService("Stats")
        local version=RS:FindFirstChild("Scenery") and "p2" or "p1"
        local session=game:GetService("HttpService"):GenerateGUID(false)
        local started=os.time()
        local seq=0
        local function bucket(key)
            return {key=key,t=0,n=0,worst=0,low=math.huge,slow=0,mem=0,reads=0,peak=0,last=0}
        end
        local all=bucket("all")
        local zones={}
        local current
        local labels={all="전체",home="로비",queue="대기",result="결과",change="장면 전환",menu="메뉴"}
        local function classify(p)
            if p.phase=="end" then return "result" end
            if p.phase~="play" then return p.phase end
            local s=p.state
            local family=p.diff==0 and "tutorial" or p.duel and "battle"..p.duel or s.players>1 and "coop"..s.players or "solo"
            local modeName=s.mode[uid] or (s.cooks[uid] and "cook" or "walk")
            local slots=({6,8,12})[s.level] or 0
            local name=family.."_d"..(p.diff or 0).."_"..modeName
            if modeName=="cook" then name..="_"..slots end
            if not labels[name] then
                local modeLabel=({Fridge="냉장고",Prep="손질",cook="불판 "..slots,walk="이동"})[modeName]
                local prefix=family=="tutorial" and "연습" or p.duel and p.duel.."v"..p.duel
                    or s.players>1 and "협동"..s.players or "싱글"
                local diff=({" 쉬움"," 보통"," 어려움"})[p.diff] or ""
                labels[name]=prefix..diff.." · "..(modeLabel or modeName)
            end
            return name
        end
        local function sample(b,dt)
            b.t+=dt
            b.n+=1
            if dt>b.worst then b.worst=dt end
            if dt>=.05 then b.slow+=1 end
        end
        local function memory(b,mb)
            b.last=mb
            b.reads+=1
            b.mem+=mb
            if mb>b.peak then b.peak=mb end
        end
        local function avg(b) return b.n/math.max(b.t,.000001) end
        local function low(b) return b.low<math.huge and b.low or -1 end
        local function worst(b) return b.worst>0 and 1/b.worst or -1 end
        local function mean(b) return b.reads>0 and b.mem/b.reads or -1 end
        local function fmt(v) return v>0 and string.format("%.1f",v) or "—" end
        local screen=Instance.new("ScreenGui")
        screen.Name="ToastBenchmark";screen.DisplayOrder=90
        screen.ResetOnSpawn=false;screen.IgnoreGuiInset=true
        screen.Parent=localPlayer:WaitForChild("PlayerGui")
        local function line(parent,text,size,color,w,h,x,y)
            local t=Instance.new("TextLabel")
            t.Size=UDim2.fromOffset(w,h);t.Position=UDim2.fromOffset(x,y)
            t.BackgroundTransparency=1;t.Text=text;t.Font=Enum.Font.GothamBold
            t.TextSize=size;t.TextColor3=color;t.BorderSizePixel=0;t.Parent=parent
            return t
        end
        local ink=Color3.fromRGB(28,37,46)
        local mint=Color3.fromRGB(134,235,202)
        local paper=Color3.fromRGB(255,248,227)
        local gold=Color3.fromRGB(255,190,78)
        local function card(obj,radius)
            obj.BackgroundColor3=ink;obj.BackgroundTransparency=.045
            local c=Instance.new("UICorner")
            c.CornerRadius=UDim.new(0,radius);c.Parent=obj
        end
        local strip=line(screen,version.."   ·   준비 중    [P]",13,mint,306,22,0,0)
        strip.AnchorPoint=Vector2.new(.5,0);strip.Position=UDim2.new(.5,0,0,2);card(strip,8)
        local panel=nil
        local configuration=nil
        local function config()
            local cam=workspace.CurrentCamera
            if cam then
                local v=cam.ViewportSize
                local value=("%dx%d_%s"):format(v.X,v.Y,Lighting.GlobalShadows and "on" or "off")
                configuration=configuration and configuration~=value and "mixed" or value
            end
        end
        local function log(b)
            if not b or b.n==0 or b.logged==b.n then return end
            b.logged=b.n
            seq+=1
            print(("TRBENCH1|%s|%s|%d|%d|%s|%.3f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%d|%d|%s|END"):format(
                version,session,started,seq,b.key,b.t,avg(b),low(b),worst(b),mean(b),
                b.peak,b.last,b.reads,b.slow,configuration or "unknown"))
        end
        local function flush()
            config()
            log(all)
            log(current)
        end
        local function report()
            local ordered={}
            for _,b in pairs(zones) do if b.n>0 then table.insert(ordered,b) end end
            table.sort(ordered,function(a,b) return a.t>b.t or (a.t==b.t and a.key<b.key) end)
            table.insert(ordered,1,all)
            local count=math.min(#ordered,11)
            local height=150+count*30
            local p=Instance.new("Frame")
            p.Name="Snapshot"
            p.Size=UDim2.fromOffset(808,height);p.Position=UDim2.fromScale(.5,.5)
            p.AnchorPoint=Vector2.new(.5,.5);p.BorderSizePixel=0
            card(p,16)
            local v=workspace.CurrentCamera.ViewportSize
            local scale=Instance.new("UIScale")
            scale.Scale=math.min(1,(v.X-14)/808,(v.Y-14)/height);scale.Parent=p
            line(p,"TOAST RUSH    /    "..version:upper().."     ·     성능 기록",21,gold,808,40,0,7)
            line(p,"측정 일시정지     ·     게임은 진행 중     ·     [P] 닫고 측정 재개",14,paper,808,23,0,47)
            local widths={208,66,78,91,82,100,95,62}
            local function row(i,values,color)
                local x=13
                for j,str in ipairs(values) do
                    line(p,str,i==0 and 13 or 15,color,widths[j],29,x,78+30*i)
                    x+=widths[j]
                end
            end
            row(0,{"구간","초","평균 FPS","1초 최저","순간 최저","평균 MB","최대 MB","50ms+"},mint)
            for i=1,count do
                local b=ordered[i]
                row(i,{labels[b.key] or b.key,string.format("%.1f",b.t),fmt(avg(b)),fmt(low(b)),
                    fmt(worst(b)),fmt(mean(b)),fmt(b.peak),tostring(b.slow)},i==1 and gold or paper)
            end
            line(p,"첫 5초와 창 이탈 제외   ·   긴 구간 순 최대 10개   ·   전체 기록은 출력에서 TRBENCH1 검색",13,mint,808,24,0,height-33)
            p.Parent=screen
            return p
        end
        local focused,skip=true,true
        local warm=5
        local lastPacket,sceneKey,previousRoom,previousPhase
        local transition=0
        local elapsed,checkpoint,window,frames=0,0,0,0
        local function suspend()
            flush()
            skip=true
            window,frames=0,0
        end
        UIS.WindowFocusReleased:Connect(function()
            focused=false;suspend()
        end)
        UIS.WindowFocused:Connect(function() focused=true;skip=true end)
        UIS.InputBegan:Connect(function(input,processed)
            if processed or input.KeyCode~=Enum.KeyCode.P or UIS:GetFocusedTextBox() then return end
            if panel then
                panel:Destroy();panel=nil;skip=true;strip.Visible=true
            else
                suspend();panel=report();strip.Visible=false
            end
        end)
        local function readMemory() return stats:GetTotalMemoryUsageMb() end
        print("TRBENCH1 "..version.."  •  5초 준비 후 자동 측정  •  P 결과 보기")
        Run.PreRender:Connect(function(dt)
            if not data or not focused or panel or dt<=0 or dt~=dt or dt==math.huge then return end
            if skip then skip=false;return end
            if data~=lastPacket then
                if lastPacket and (data.room~=previousRoom or data.phase~=previousPhase) then transition=1 end
                previousRoom,previousPhase=data.room,data.phase
                lastPacket=data
                sceneKey=classify(data)
            end
            if warm>0 then
                local n=math.ceil(warm)
                warm-=dt
                if math.ceil(warm)~=n then
                    strip.Text=version.."    준비 "..math.max(0,math.ceil(warm)).."초    ·    [P] 결과"
                end
                transition=math.max(0,transition-dt)
                return
            end
            local key=transition>0 and "change" or ui.modal and "menu" or sceneKey
            transition=math.max(0,transition-dt)
            if not current or current.key~=key then
                if current then flush() end
                current=zones[key] or bucket(key);zones[key]=current
                window,frames=0,0
            end
            sample(all,dt);sample(current,dt)
            window+=dt;frames+=1
            if window>=.9999999 then
                local rate=frames/window
                all.low=math.min(all.low,rate);current.low=math.min(current.low,rate)
                window,frames=0,0
            end
            elapsed+=dt
            if elapsed>=.9999999 then
                elapsed=0
                config()
                local ok,value=pcall(readMemory)
                if ok and type(value)=="number" and value>0 and value<math.huge then
                    memory(all,value);memory(current,value)
                end
                strip.Text=("%s   ·   평균 %s FPS    %s MB    [P] 결과"):format(version,fmt(avg(all)),fmt(all.last))
            end
            if all.t>=checkpoint and all.t>=.9999999 then
                checkpoint=all.t+4.9999999
                flush()
            end
        end)
    end)
end
