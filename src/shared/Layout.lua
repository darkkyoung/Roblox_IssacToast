-- Use a single top row on short screens; keep the center and both thumb zones free.
return function(w,h)
    local short=h<390 and w>=480
    local stats=if short then math.min(210,w*.36) else math.min(390,w-62)
    local cardX=if short then stats+8 else 4
    return {stats=stats,short=short,cardX=cardX,cardY=if short then 1 else 30,
        cardW=w-cardX-58,cardH=48,bookX=w-50,bookY=2,bookTop=if short then 53 else 81,hintW=math.min(420,w-16),
        hintY=math.max(if short then 54 else 80,h*.5+16),auxY=h-54}
end
