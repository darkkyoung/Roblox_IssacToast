local C = {}
C.ingredients = {"Bread", "CornEgg", "Ham", "Cheddar", "SweetSauce"}
C.label = {Bread="식빵", CornEgg="계란", Ham="햄", Cheddar="치즈", SweetSauce="소스", Toast="햄치즈 토스트", Parcel="포장 토스트"}
C.prep = {Bread="빵 썰기", CornEgg="계란물 섞기", Ham="햄 썰기", Cheddar="치즈 나누기", SweetSauce="소스 소분"}
C.color = {Bread={239,188,111}, CornEgg={250,210,78}, Ham={216,129,127}, Cheddar={248,159,54}, SweetSauce={186,114,68}, Toast={211,151,82}, Parcel={230,213,180}}
C.prepSeconds = 1.15
C.batch = 4
C.binCap = 8
C.initial = {Bread=2, CornEgg=1, Ham=1, Cheddar=1, SweetSauce=1}
C.capacity = {4,6,8}
C.upgradeAt = {1,3}
C.traySize = 4
C.carryCap = 4
C.reach = 13
C.heat = {low=1, high=3.5}
C.tip = {Prep="손질대", Wrap="포장대", Guest="주문 손님", Focus="불판 앞", Upgrade="불판 확장", Waste="폐기통"}
function C.title(key)
    if not key then return "" end
    local prefix, id = key:match("^(%a+)_(%w+)$")
    if prefix == "Raw" then return C.label[id].." 원재료" end
    if prefix == "Bin" then return C.label[id].." 바스켓" end
    if prefix == "Hot" then return "불판 "..id end
    if prefix == "Rack" then return "작업대 "..id end
    return C.tip[key] or ""
end
return C
