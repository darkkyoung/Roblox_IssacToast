"""Preserve CFrame and compare both places against the map, not just each other."""
from collections import Counter
import hashlib, json, math, subprocess, tempfile
from xml.etree import ElementTree as ET
from world import ROOT, layout, geometry, identity, cfg, lua

base=ROOT/'build/ToastRush-P1F'
classes={'Part','SpawnLocation'}
scripts={'ModuleScript','Script','LocalScript'}
fields='X Y Z R00 R01 R02 R10 R11 R12 R20 R21 R22'.split()

def read(tree):
    found={}
    def walk(node,path):
        cls=node.get('class')
        p={prop.get('name'):prop for prop in node.find('Properties')}
        key=path+'/'+p['Name'].text if path else p['Name'].text
        if cls in classes:
            assert key.startswith('Workspace/Blockout/'),key
            key=key[len('Workspace/Blockout/'):]
            assert key not in found and 'Position' not in p,key
            frame=p.get('CFrame')
            assert frame is not None and frame.tag=='CoordinateFrame' and Counter(i.tag for i in frame)==Counter(fields),key
            assert len(node.findall('Properties/*[@name="CFrame"]'))==1,key
            size=p.get('size') if 'size' in p else p['Size']
            assert p['Anchored'].text=='true',key
            found[key]=(cls,[float(frame.find(i).text) for i in fields],[float(size.find(i).text) for i in fields[:3]])
        for child in node.findall('Item'):walk(child,key)
    for i in tree.findall('Item'):walk(i,'')
    return found

def compare(actual,reference):
    assert actual.keys()==reference.keys(),actual.keys()^reference.keys()
    for path,(kind,frame,size) in actual.items():
        k,f,s=reference[path]
        assert kind==k and len(frame)==12 and len(size)==3 and min(size)>0,path
        assert all(math.isfinite(x) and abs(x-y)<1e-4 for x,y in zip(frame+size,f+s)),path
        assert frame[3:]==identity,path

def validate():
    expected=geometry(layout())
    model=json.loads((ROOT/'src/world.model.json').read_text(encoding='utf8'))
    assert model==layout() and '"Position":' not in json.dumps(model)
    assert len(expected)==466,len(expected)
    assert expected['Lobby/Spawn'][0]=='SpawnLocation'
    for room,offset in cfg['kitchens'].items():
        for grill in ('GrillA','GrillB'):
            slots=[expected[f'{room}/{grill}/Slot{i:02}'][1][:3] for i in range(1,7)]
            assert len(set(map(tuple,slots)))==6
        for key in ['Entrance','Exit','Ceiling','Door','GreaserRack','MoldRack','FuturePickup','WestWall','EastWall','ServeStation','WrapStation','RestA','RestB']+[f'Spawn{i:02}' for i in range(1,5)]+[f'Customer{i:02}' for i in range(1,7)]:
            assert room+'/'+key in expected
        assert expected[room+'/Entrance'][1][2]<expected[room+'/ServeStation'][1][2]<offset[2]
    for difficulty in cfg['kitchens']:
        for n in range(1,5):
            id_=difficulty if n==4 else difficulty+str(n)
            for suffix in ('','Cap','Awning','Window','Door'):
                assert 'Lobby/'+id_+suffix in expected
    xml=ET.parse(str(base)+'.rbxlx')
    coords=read(xml)
    compare(coords,expected)
    sources=Counter(p.read_text(encoding='utf8') for p in (ROOT/'src').glob('*/*.lua'))
    with tempfile.TemporaryDirectory(dir=ROOT/'build',prefix='tmp') as temp:
        decoded=temp+'/decoded.rbxlx'
        subprocess.run(['rbxmk','run','scripts/decode.lua',str(base)+'.rbxl',decoded],cwd=ROOT,check=True)
        binary=ET.parse(decoded)
        other=read(binary)
        compare(other,expected)
        compare(other,coords)
        for tree in (xml,binary):
            for node in tree.findall('.//Item[@class="Part"]'):
                props={p.get('name'):p.text for p in node.find('Properties')}
                n=props['Name']
                if n.startswith('Slot') or n.startswith(('IngredientBin_','SauceBin_')) and 'Rim' not in n:
                    assert props.get('CanQuery','true')=='true' and float(props.get('Transparency',0))==0,n
                if n.startswith(('Mark','Drawer','Pull')) or 'Rim' in n:
                    assert props['CanQuery']==props['CanCollide']=='false',n
            counts=Counter(i.get('class') for i in tree.findall('.//Item'))
            assert counts['PointLight']==18
            assert counts['Script']==counts['LocalScript']==counts['SpawnLocation']==1
            assert not any(counts[c] for c in ['MeshPart','WedgePart','UnionOperation','Seat','VehicleSeat'])
            code=[i.find('Properties/*[@name="Source"]').text for i in tree.findall('.//Item') if i.get('class') in scripts]
            if tree is binary:
                with open(decoded+'.json',encoding='utf8') as f:code=json.load(f)
            assert Counter(code)==sources
    # Regression: reproduce a Position-only encoding and a displaced slot in memory.
    bad=xml.find('.//Item[@class="Part"]/Properties/CoordinateFrame')
    bad.tag='Vector3'
    bad.set('name','Position')
    try:read(xml)
    except AssertionError:pass
    else:raise RuntimeError('Position-only accepted')
    other['hard/GrillB/Slot06'][1][0]+=1
    try:compare(other,expected)
    except AssertionError:pass
    else:raise RuntimeError('Misplaced slot accepted')
    print(f'PASS {len(coords)} anchored CFrames / sizes / rotations: config, JSON, RBXLX and independently decoded RBXL')
    print(f'PASS {sum(sources.values())} embedded Luau sources; 1 server and 1 client entry; rejected Position-only and displaced slot')
    for suffix in ['.rbxl','.rbxlx']:
        path=ROOT/'build'/(base.name+suffix)
        print(path.name,hashlib.sha256(path.read_bytes()).hexdigest())
    return coords

if __name__=='__main__':validate()
