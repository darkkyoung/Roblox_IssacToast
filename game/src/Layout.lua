-- Counter coordinates are in local cafe space, matching the editable place.
local L = {shelves={}, targets={}, stride=480}
local function add(key,x,y,z,w,d)
    L.targets[key]={x=x,y=y,z=z,w=w,d=d}
end
function L.setup(G)
    for i,kind in ipairs(G.ingredients) do add("Bin_"..kind,-6.3+(i-1)*1.8,3.42,-2.45,1.8,1.85) end
    for i,k in ipairs(G.ingredients) do
        L.shelves["Cold_"..k]={x=11+(i%2==0 and .735 or -.735),y=6.38-math.floor((i-1)/2)*1.76,z=-.646}
    end
    for i=1,12 do add("Hot_"..i,-3.36+((i-1)%4)*1.64,3.41,-.56+math.floor((i-1)/4)*1.69,1.64,1.69) end
    for i=1,2 do
        local z=i==1 and -.56 or 1.13
        add("Board_"..i,-5.8,3.41,z,2.98,1.69)
        add("Pass_"..i,3.65,3.41,z,2.18,1.69)
    end
    add("Waste",6.06,3.41,-.56,2.42,1.69)
    add("Prep",6.06,3.41,1.13,2.42,1.69)
    for i,x in ipairs({0,-4.8,4.8}) do add("Guest_"..i,x,0,12.95,4,3) end
    return L
end
-- One coordinate system for server decisions, camera positions and world picking.
L.plans={
    {width=26.4,depth=27,step=0,row=0},
    {width=46,depth=30,step=24,row=0},
    {width=50,depth=42,step=26,row=14},
    {width=54,depth=46,step=28,row=16},
}
local stations={}
for n,p in ipairs(L.plans) do
    local row={}
    for i=1,n do
        row[i]=table.freeze({x=(i-1)%2*p.step,z=i>2 and -p.row or 0,
            fridge=i==1 or (i==3 and n==4),prep=i==1 or i==3})
    end
    stations[n]=row
end
function L.station(n,i)
    return stations[n][i]
end
function L.guestX(n,i)
    if n<=2 then return L.plans[n].step/2+L.targets["Guest_"..i].x end
    return i==1 and 0 or i==2 and L.plans[n].step or -4.8
end
function L.inside(n,x,y,z)
    local p=L.plans[n]
    return y>=-8 and math.abs(x-p.step/2)<=p.width/2+.6 and z<=22 and z>=21.4-p.depth
end
function L.closest(n,x,z,key)
    local best,dist
    for i=1,n do
        local a=L.station(n,i)
        if (key~="Fridge" or a.fridge) and (key~="Prep" or a.prep) then
            local tx=key=="Fridge" and 11 or key=="Prep" and 6.06 or 0
            local d=(x-a.x-tx)^2+(z-a.z-4.5)^2
            if not dist or d<dist then best,dist=i,d end
        end
    end
    return best
end
function L.nearest(x,z,held,n)
    n=n or 1
    if held and held.kind=="RawBundle" then return "Prep" end
    local f=L.station(n,L.closest(n,x,z,"Fridge"))
    if not held and math.abs(x-f.x-11)<=3 and z-f.z>=.4 and z-f.z<=6.6 then return "Fridge" end
    return ""
end
function L.canReach(x,y,z,op,key,cook)
    if op=="exit" or op=="cancel" or op=="discard" then return true end
    if y<0 or y>9 then return false end
    if (op=="enter" and key=="Fridge") or L.shelves[key] then
        return math.abs(x-11)<=3.8 and z>=.4 and z<=6.6
    end
    if z<2.3 or z>9.65 or math.abs(x)>9 then return false end
    if op=="enter" then return z<=7.8 and math.abs(x)<=7.9 end
    local t=L.targets[key]
    if not t then return false end
    if cook then return z<=7.8 and math.abs(x)<=7.9 and t.y>0 end
    return (x-t.x)^2+(z-t.z)^2 <= (t.y>0 and 8.3 or 9)^2
end
function L.allowed(n,i,x,y,z,op,key,cook)
    if not i or i<1 or i>n then return false end
    local a=L.station(n,i)
    if (key=="Fridge" or L.shelves[key]) and not a.fridge then return false end
    if key=="Prep" and not a.prep then return false end
    local guest=tonumber(key:match("^Guest_([123])$") or "")
    if guest then
        return not cook and y>=0 and y<=9 and z>=3.95 and z<=9.65
            and (x-L.guestX(n,guest))^2+(z-12.95)^2<=81
    end
    return L.canReach(x-a.x,y,z-a.z,op,key,cook)
end
-- Same pitch as the six awnings in tools/street.py. Street is never copied with a room.
L.front=-212
L.spawnZ=L.front+40
L.shops={}
for i=1,6 do
    local d=math.ceil(i/2)
    local team=i%2==0
    L.shops[i]={x=(team and 31 or -31)+(d-2)*15,diff=d,team=team,title=({"쉬움","보통","어려움"})[d]..(team and " · 협동" or " · 혼자")}
end
L.shops[7]={x=12,duel=1,title="1 vs 1  ·  배틀"}
L.shops[8]={x=-12,duel=2,title="2 vs 2  ·  배틀"}
L.back=L.front+82
function L.inStreet(v)
    local z=v.Z-L.front
    return math.abs(v.X)<=76 and z>=-4.4 and z<=84.3 and v.Y>=-1 and v.Y<=15
end
function L.near(v,door)
    if not L.inStreet(v) then return nil end
    for i,f in ipairs(L.shops) do
        local depth=f.duel and L.back-v.Z or v.Z-L.front
        local halfWidth=if not door then 6.9 elseif f.duel then 2.25 elseif f.team then 3.0 else 2.1
        if math.abs(v.X-f.x)<=halfWidth and depth<=(door and 1.12 or 9.5) then return i end
    end
    return nil
end
return L
