-- Counter coordinates are in local cafe space, matching the editable place.
local L = {shelves={}, targets={}, stride=480,pitch=26.36}
local function add(key,x,y,z,w,d)
    L.targets[key]={x=x,y=y,z=z,w=w,d=d}
end
function L.setup(G)
    for i,kind in ipairs(G.ingredients) do add("Bin_"..kind,-6.3+(i-1)*1.8,3.42,-2.45,1.8,1.85) end
    for i,k in ipairs(G.ingredients) do
        L.shelves["Cold_"..k]={x=11+(i%2==0 and .735 or -.735),y=6.38-math.floor((i-1)/2)*1.76,z=-.646}
    end
    for i=1,8 do add("Hot_"..i,-3.36+((i-1)%4)*1.64,3.41,i>4 and 1.13 or -.56,1.64,1.69) end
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
function L.nearest(x,z,held)
    x=x-math.floor(x/L.pitch+.5)*L.pitch
    if not held and x>=8 and z<=6.6 then return "Fridge" end
    if held and held.kind=="RawBundle" then return "Prep" end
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
