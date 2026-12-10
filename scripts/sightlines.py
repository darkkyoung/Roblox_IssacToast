"""Geometry QA, not Studio physics. Sample walkable head/over-shoulder rays on the decoded counter."""
from collections import deque
from math import ceil, hypot, inf
from world import cfg, layout

def slab(origin,end,box):
    lo,hi=0.,1.
    for a,b,c,w in zip(origin,end,*box):
        d=b-a
        if abs(d)<1e-9:
            if abs(a-c)>w/2:return inf
        else:
            u,v=(c-w/2-a)/d,(c+w/2-a)/d
            lo=max(lo,min(u,v));hi=min(hi,max(u,v))
            if hi<lo:return inf
    return lo

def check(coords):
    off=cfg['kitchens']['normal']
    room=next(r for r in layout()['Children'] if r['Name']=='normal')
    geom={};collide={}
    def visit(node,prefix=''):
        key=prefix+node['Name']
        if 'Properties' not in node:
            for child in node['Children']:visit(child,key+'/')
            return
        props=node['Properties'];_,frame,sz=coords['normal/'+key]
        pt=[v-offset for v,offset in zip(frame,off)]
        if props.get('CanQuery',True):geom[key]=(pt,sz)
        if props['CanCollide'] and pt[1]+sz[1]/2>.3 and pt[1]-sz[1]/2<5:collide[key]=(pt,sz)
    for child in room['Children']:visit(child)
    slots=[k for k in geom if '/Slot' in k]
    supplies=[k for k in geom if ('Bin_' in k and 'Rim' not in k) or k in cfg['toolRacks']]
    targets=slots+supplies+list(cfg['stations'])
    assert len(set(targets))==26
    # Test a completely loaded plate and rail. Food using the same key is a valid hit.
    shapes=list(geom.items())
    for k in slots+supplies:
        (x,y,z),s=geom[k];w,h,d=(1.38,.35,1.37) if k in slots else (1.18,.28,1.03)
        if 'Sauce' in k:h=1.04
        if 'CornEgg' in k and k in supplies:h=.65
        shapes.append((k,([x,y+s[1]/2+h/2,z],[w,h,d])))
    def walk(x,z):
        return abs(x)<20.5 and -8<z<13.5 and all(abs(x-c[0])>=w[0]/2+.91 or abs(z-c[2])>=w[2]/2+.91 for c,w in collide.values())
    for x,z in cfg['cookSpawns']:assert walk(x,z)
    assert all(hypot(x-a,z-b)>=3.5 for i,(x,z) in enumerate(cfg['cookSpawns']) for a,b in cfg['cookSpawns'][i+1:])
    start=(round(cfg['cookSpawns'][0][0]),round(cfg['cookSpawns'][0][1]))
    dist={start:0};q=deque([start])
    while q:
        x,z=p=q.popleft()
        for n in [(x+1,z),(x-1,z),(x,z+1),(x,z-1)]:
            if n not in dist and walk(*n):dist[n]=dist[p]+1;q.append(n)
    route={}
    for k in targets:
        (x,y,z),sz=geom[k]
        # Multiple working points, not an eye floating inside the counter.
        if k=='ServeStation':goal=(9,y+sz[1]/2,z)
        else:goal=(x,y+sz[1]/2,z)
        good=[]
        for (a,b),steps in dist.items():
            if k!='ServeStation' and b<1:continue
            if k=='ServeStation' and b>=-4:continue
            if hypot(max(0,abs(a-x)-sz[0]/2),max(0,abs(b-z)-sz[2]/2))>6.49:continue
            if abs(goal[0]-a)>4.0 or b<goal[2]+.35:continue
            def visible(eye):
                hit=min(shapes,key=lambda piece:slab(eye,goal,piece[1]))
                return {'BinOpening':'Trash','PaperRack':'WrapStation'}.get(hit[0],hit[0])==k and slab(eye,goal,hit[1])<inf
            if all(visible(eye) for eye in [(a,4.3,b),(a,5.45,b),(a+.65,7.25,b+5.5)]):
                good.append(steps)
        assert good,('unreachable/occluded target',k)
        route[k]=min(good)
    print('PASS 26/26 targets: walkable approach + unobstructed rays at two eye heights and elevated third person; populated plate/rail AABB model')
    print('PASS 4 non-overlapping spawn footprints; pass approachable in',route['ServeStation'],'one-stud aisle steps from first spawn (grid model)')
