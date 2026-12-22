"""Confirm all six baked models survive placement and check the walking routes."""
import json
from pathlib import Path
from street import Z
from boutiques import NAMES,create

def check_lobby(parts,rot):
    total=0
    for i,name in enumerate(NAMES):
        shop=[p for p in parts if p['group']==f'Store{i+1}']
        team,tier=i%2,i//2
        x=(31 if team else -31)+(tier-1)*15
        local=json.loads((Path(__file__).resolve().parents[1]/'assets'/(name+'.json')).read_text())
        assert local==create(i)
        for p in local:
            p['pos'][0]+=x
            p['pos'][2]+=Z
        assert shop==local
        total+=len(local)
        assert not any('label' in p for p in shop)
        names=[p['name'] for p in shop]
        assert names.count('ToqueBand')==((3 if tier==2 else 2) if team else 1)
        assert names.count('Scallop')==11
        assert names.count('Handle')==2*team
        assert names.count('LobbyDoor')==1-team
        assert ('Stem','Spatula','Flame')[tier] in names
        assert ('Slate','Bin','FireCrown')[tier] in names
        assert ('Finial' in names)==bool(team and tier==2)
        for p in parts:
            own=p['group']==f'Store{i+1}'
            if not own and not p.get('collide'):continue
            matrix=rot(p.get('rot',(0,0,0)))
            dx,dy,dz=(sum(abs(matrix[j*3+k])*p['size'][k]/2 for k in range(3)) for j in range(3))
            px,py,pz=p['pos']
            if own:
                # Exact projected support for an ellipsoid.
                if p.get('shape')=='Ball':
                    dx=sum((matrix[k]*p['size'][k]/2)**2 for k in range(3))**.5
                assert abs(px-x)+dx<7.5,(name,p['name'],px,dx)
            clear=(3 if team else 2.1) if p.get('collide') else 1.5
            blocked=(abs(px-x)<dx+clear and py+dy>.35 and py-dy<5.8
                     and pz+dz>Z-.04 and pz-dz<Z+9.5)
            assert not blocked,(name,p['group'],p['name'])
    print('PASS six facades:',total,'placed parts match source, no lettering, 15-stud lots, clear approaches',flush=True)
