"""Compare logical plan and physical models. Walk routes use 1.35 stud horizontal clearance."""
from collections import deque
from pathlib import Path
import re
def verify(n,parts,plan,original):
    w,d,step,row=plan
    source=Path('src/Layout.lua').read_text()
    assert '{width=%d,depth=%d,step=%d,row=%d}'%plan in source
    base=next(p for p in parts if p['name']=='CafeFloor')
    assert base['size'][::2]==[w,d]
    groups={p['group'] for p in parts}
    for prefix,expect in [('Grill',n),('Prep',(n+1)//2),('Fridge',1+(n==4)),('Service',1+(n>=3))]:
        assert sum(bool(re.fullmatch(prefix+r'\d+',g)) for g in groups)==expect
    obstacles=[]
    for p in parts:
        x,y,z=p['pos'];a,b,c=p['size']
        if not p.get('collide') or y+b/2<.4 or y-b/2>5.75:continue
        obstacles.append((x,z,a/2+1.35,c/2+1.35))
    def clear(x,z):
        return abs(x-step/2)<w/2-1.35 and 22-d+1.35<z<=8 and all(abs(x-a)>r or abs(z-b)>u for a,b,r,u in obstacles)
    goals=set()
    for i in range(n):
        x,z=(i%2)*step,-(i//2)*row
        grill='Grill'+str(i+1)
        top=next(p for p in parts if p['group']==grill and p['name']=='Worktop')
        assert top['pos']==[x,3.145,z-.49]
        goals.update([(x,z+5),(x+4,z+5)])
        if i%2==0:goals.add((x+6,z+5))
        if i==0 or (n==4 and i==2):goals.add((x+11,z+4))
    for x in ([step//2] if n==2 else [0,step]):
        goals.update((x+k,8) for k in (-5,0,5))
    frontier=deque([(0,5)])
    seen=set()
    while frontier:
        x,z=frontier.popleft()
        if (x,z) in seen or not clear(x,z):continue
        seen.add((x,z));frontier.extend([(x-1,z),(x+1,z),(x,z+1),(x,z-1)])
    assert goals<=seen,goals-seen
    # v074 clone pruning in Service.server.lua, using the original group positions.
    old=sum(1 for i in range(n) for p in original if not (
        ((i and p['pos'][0]<0) or (i<n-1 and p['pos'][0]>0)) and
        ((p['group']=='Walls' and abs(p['pos'][0])>11) or
        (p['group'] in ['Neighbors','Street','Sidewalk'] and abs(p['pos'][0])>13.18))))
    assert len(parts)<old
    print('PASS geometry',n,'players,',len(goals),'reachable points; old / new venue parts',old,len(parts))
