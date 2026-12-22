"""Validate local GLB export independently, before using the parts in a place."""
import sys, struct, json, hashlib
from pathlib import Path
from boutiques import NAMES,create
def verify(folder):
    for i,shop in enumerate(NAMES):
        path=Path(__file__).resolve().parents[1]/'assets'/(shop+'.json')
        model=json.loads(path.read_text())
        assert model==create(i)
        glb=(folder/(shop+'.glb')).read_bytes()
        tag,ver,size,n,kind=struct.unpack_from('<4sIII4s',glb)
        assert tag==b'glTF' and ver==2 and size==len(glb) and kind==b'JSON'
        gl=json.loads(glb[20:20+n])
        prim=[p for m in gl['meshes'] for p in m['primitives']]
        points=[gl['accessors'][p['attributes']['POSITION']] for p in prim]
        low=[min(p['min'][k] for p in points) for k in range(3)]
        high=[max(p['max'][k] for p in points) for k in range(3)]
        assert low[0]>-7.5 and high[0]<7.5 and -.1<low[1]<.1 and high[1]>13
        assert -10<low[2]<-9 and 4.7<high[2]<6 and gl['scenes'][0]['nodes']
        assert all('uri' not in a for a in gl['buffers'])
        print(shop,len(model),'parts',len(prim),'material groups',hashlib.sha256(path.read_bytes()).hexdigest())
if __name__=='__main__':verify(Path(sys.argv[1]))
