"""Build a self contained place from the local Luau and primitive model sources."""
import json,os,subprocess,sys,hashlib,shutil,math,tempfile,collections
from pathlib import Path
from xml.etree import ElementTree as ET
from world import world
from street import street
from models import models
from pantry import props as pantry_props
R=Path(__file__).resolve().parents[1]
os.chdir(R)
def run(*args,**kw): return subprocess.run(args,check=True,**kw)
def rot(r):
    x,y,z=map(math.radians,r)
    a,b,c=map(math.cos,(x,y,z));d,e,f=map(math.sin,(x,y,z))
    return [b*c,-b*f,e,a*f+d*e*c,a*c-d*e*f,-d*b,d*f-a*e*c,d*c+a*e*f,a*b]
def fill(parent,p):
    n=p['name'];i=1
    while n in parent:
        i+=1;n=p['name']+'_'+str(i)
    assert min(p['size'])>0
    prop={'Anchored':True,'Size':p['size'],'CFrame':p['pos']+rot(p.get('rot',[0]*3)),
        'Color':[c/255 for c in bytes.fromhex(p['color'])], 'Material':p.get('material','SmoothPlastic'),
        'TopSurface':'Smooth','BottomSurface':'Smooth','CanCollide':p.get('collide',False),'CanTouch':False,
        'CanQuery':p.get('collide',False),'Transparency':p.get('transparency',0),
        'CastShadow':p.get('transparency',0)<.3 and p['name'] not in ['Ceiling','Roof','RoofTop']}
    shape=p.get('shape','Block')
    if shape!='Block':prop['Shape']=shape
    parent[n]={'$className':'Part','$properties':prop}
    return prop
def make():
    part={'$className':'Model'}
    for p in world():fill(part.setdefault(p['group'],{'$className':'Model'}),p)
    for group in list(part.values()):
        if type(group)!=dict:continue
        for key,p in group.items():
            if key in ('Fluorescent','StripLight'):
                p['Softbox']={'$className':'SurfaceLight','$properties':{'Face':'Bottom','Angle':130,'Range':16 if key=='StripLight' else 7,'Brightness':.68 if key=='StripLight' else .45,'Color':[1,.93,.80],'Shadows':False}}
    W={'$className':'Workspace','$properties':{'StreamingEnabled':False,'FallenPartsDestroyHeight':-60},'Shop':part}
    # Unused venues stay in ServerStorage, never part of an idle client's scene.
    from venues import venue,plans
    sys.path.insert(0,str(R/'tests'))
    from venue_checks import verify
    templates={'$className':'Folder'}
    for n in plans:
        model={'$className':'Model'}
        parts=venue(n)
        verify(n,parts,plans[n],world())
        for p in parts:
            group=model.setdefault(p['group'],{'$className':'Model'})
            fill(group,p)
            if p['name']=='StripLight':
                group[p['name']]['Softbox']={'$className':'SurfaceLight','$properties':{'Face':'Bottom','Range':17,'Angle':125,'Brightness':.7,'Color':[1,.93,.8],'Shadows':False}}
        templates['Team'+str(n)]=model
    from shared_art import compact
    compact(part,templates)
    lane={'$className':'Model'}
    W['MorningStreet']=lane
    layout=street()
    sys.path.insert(0,str(R/'tests'))
    from lobby_art import check_lobby
    check_lobby(layout,rot)
    for p in layout:
        group=lane.setdefault(p['group'],{'$className':'Model'})
        fill(group,p)
        if 'label' in p:
            group[p['name']]['Sign']={'$className':'SurfaceGui','$properties':{'Face':'Front' if p.get('front') else 'Back','SizingMode':'FixedSize','CanvasSize':[1100,round(1100*p['size'][1]/p['size'][0])],'LightInfluence':0.05},
                'Lettering':{'$className':'TextLabel','$properties':{'Size':{'UDim2':[[.94,0],[.84,0]]},'Position':{'UDim2':[[.03,0],[.08,0]]},'BackgroundTransparency':1,
                    'Text':p['label'],'Font':'GothamBlack','TextScaled':True,'TextColor3':[1,.975,.858]}}}
    props=fill(W,{'name':'Start','pos':[0,.12,4.88],'size':[5,.12,3],'color':'FEF5BD','transparency':1})
    W['Start']['$className']='SpawnLocation'
    props.update(Neutral=True,Duration=0)
    arts={'$className':'Folder'}
    for name,ps in {**models(),**pantry_props()}.items():
        m={'$className':'Model'}
        for p in ps:fill(m,p)
        arts[name]=m
    rs={'$className':'ReplicatedStorage','Art':arts,'CounterEvent':{'$className':'RemoteEvent'}}
    for name in ['Game','Supply','Layout','Display','Interface','Coach','Records','Ranking','Operations','Economy','Profiles','Griddles','Scenery']:
        rs[name]={'$path':'src/'+name+'.lua'}
    project={'name':'Toast Rush - Morning Club',
        'tree':{'$className':'DataModel','ServerStorage':{'$className':'ServerStorage','Venues':templates},'Workspace':W,'ReplicatedStorage':rs,
        'StarterPlayer':{'$className':'StarterPlayer','$properties':{'CameraMinZoomDistance':.5,'CameraMaxZoomDistance':10,'EnableMouseLockOption':False},
            'StarterPlayerScripts':{'$className':'StarterPlayerScripts','Main':{'$path':'src/Main.client.lua'}}},
        'ServerScriptService':{'$className':'ServerScriptService','Service':{'$path':'src/Service.server.lua'}},
        'Lighting':{'$className':'Lighting','$properties':{'ClockTime':10.5,'Ambient':[.62,.57,.534],'Brightness':2.4,'OutdoorAmbient':[.69,.69,.73],'GlobalShadows':True,'EnvironmentDiffuseScale':.35,'EnvironmentSpecularScale':.3,'ShadowSoftness':.35},
            'Warm':{'$className':'ColorCorrectionEffect','$properties':{'Contrast':.045,'Saturation':.07,'TintColor':[1,.985,.955]}}}}}
    Path('default.project.json').write_text(json.dumps(project,ensure_ascii=False,separators=(',',':'))+'\n')
    return project
def parse(path,facades=None):
    parts={};sources={}
    def visit(par,path=''):
        for node in par.findall('Item'):
            a={p.get('name'):p for p in node.find('Properties')}
            n=path+'/'+a['Name'].text
            k=node.get('class')
            if k in ('Part','SpawnLocation'):
                assert a['Anchored'].text=='true'
                if facades is not None and n.startswith('/Workspace/MorningStreet/Store'):
                    facades[n]=(int(a['Color3uint8'].text)&0xffffff,int(a['Material'].text),
                                int(a['shape'].text) if 'shape' in a else 1,a['CanCollide'].text=='true')
                size=a['size'] if 'size' in a else a['Size']
                parts[n]=[float(x.text) for f in (a['CFrame'],size) for x in f]
            if k in ('Script','LocalScript','ModuleScript'):sources[n]=a['Source'].text
            visit(node,n)
    visit(ET.parse(path).getroot())
    return parts,sources
def main():
    if not __debug__:raise Exception('Please run without -O')
    spec=make()
    scripts=sorted(Path('src').glob('*.lua'))
    for s in scripts:run('luau-compile',s,stdout=subprocess.DEVNULL)
    run('luau-analyze',*scripts)
    print('Luau compiled, analysed',len(scripts),'scripts',flush=True)
    for test in sorted(Path('tests').glob('*.luau')):run('luau',test)
    out=Path('build');out.mkdir(exist_ok=True)
    binp=out/'ToastRush-v0.8.0-p2.rbxl';xml=binp.with_suffix('.rbxlx')
    for f in (binp,xml):run('rojo','build','default.project.json','-o',f)
    with tempfile.TemporaryDirectory(dir=R) as tmp:
        t=Path(tmp)/'server.luau'
        t.write_text(Path('tests/transport.txt').read_text().replace('-- INSERT SERVICE HERE',Path('src/Service.server.lua').read_text()))
        run('luau',t)
        client=Path('tests/client.txt').read_text()
        for module,src in [('SCENERY','Scenery'),('GRIDDLES','Griddles'),('DISPLAY','Display'),('INTERFACE','Interface'),('MAIN','Main.client')]:
            mark='-- INSERT '+module+' HERE'
            assert client.count(mark)==1
            client=client.replace(mark,Path('src/'+src+'.lua').read_text())
        t=Path(tmp)/'client.luau'
        t.write_text(client)
        run('luau',t)
        dest=Path(tmp)/'frombinary.rbxlx'
        run('rbxmk','run','tools/decode.lua',str(binp.resolve()),str(dest))
        binary_art={};xml_art={};wanted={}
        bp,bs=parse(dest,binary_art);xp,xs=parse(xml,xml_art)
        assert bp.keys()==xp.keys()
        assert bs.keys()==xs.keys()
        scriptdata=collections.Counter(p.read_text() for p in scripts)
        assert scriptdata==collections.Counter(xs.values())==collections.Counter(json.loads(Path(str(dest)+'.json').read_text()))
        inputs={}
        def check(node,path=''):
            if node.get('$className') in ('Part','SpawnLocation'):
                a=node['$properties'];inputs[path]=a['CFrame']+a['Size']
                if path.startswith('/Workspace/MorningStreet/Store'):
                    rgb=sum(round(c*255)<<shift for c,shift in zip(a['Color'],(16,8,0)))
                    wanted[path]=(rgb,{'SmoothPlastic':272,'Metal':1088,'Neon':288}[a['Material']],
                                  {'Ball':0,'Block':1,'Cylinder':2}[a.get('Shape','Block')],a['CanCollide'])
            for k,v in node.items():
                if not k.startswith('$') and isinstance(v,dict):check(v,path+'/'+k)
        check(spec['tree'])
        assert set(inputs)==set(bp)
        assert wanted and wanted==binary_art==xml_art
        print('PASS source vs RBXL vs RBXLX:',len(wanted),'store colors, materials, shapes and collisions')
        for p,nums in inputs.items():
            for reads in [bp,xp]:
                assert len(reads[p])==15 and all(abs(a-b)<.0001 for a,b in zip(reads[p],nums)),(p,reads[p],nums)
        print('Source vs independent binary decode vs XML: PASS',len(bp),'positions/rotations/sizes and',len(bs),'script contents')
    kit=ET.Element("roblox",version="4")
    tree=ET.parse(xml).getroot()
    for parent,name in [("Workspace","Shop"),("Workspace","MorningStreet"),("ReplicatedStorage","Art"),("ServerStorage","Venues")]:
        root=tree.find("Item[@class='%s']"%parent)
        child=next(i for i in root.findall("Item") if i.find('Properties/*[@name="Name"]').text==name)
        kit.append(child)
    kitfile=out/"ToastRush-v0.8.0-p2-Models.rbxmx"
    ET.ElementTree(kit).write(kitfile,encoding='utf-8')
    kp,ks=parse(kitfile)
    assert not ks and len(kp)==len(xp)-1
    print("Standalone model kit: PASS",len(kp),"parts and zero scripts")
    run("rbxmk","run","tools/checkkit.lua",str(kitfile.resolve()),str(len(kp)))
    stores=ET.Element("roblox",version="4")
    streetnode=next(a for a in kit if a.find('Properties/*[@name="Name"]').text=='MorningStreet')
    for store in streetnode.findall("Item"):
        if store.find('Properties/*[@name="Name"]').text in {'Store'+str(i) for i in range(1,7)}:
            stores.append(store)
    storefile=out/"ToastRush-v0.8.0-p2-Storefronts.rbxmx"
    ET.ElementTree(stores).write(storefile,encoding='utf-8')
    sp,ss=parse(storefile)
    assert not ss and len(stores)==6
    assert sp=={k[len('/Workspace/MorningStreet'):]:v for k,v in xp.items() if k.startswith('/Workspace/MorningStreet/Store')}
    run("rbxmk","run","tools/checkkit.lua",str(storefile.resolve()),str(len(sp)),"stores")
    for p in [binp,xml,kitfile,storefile]:print(hashlib.sha256(p.read_bytes()).hexdigest(),p)
if __name__=='__main__':main()
