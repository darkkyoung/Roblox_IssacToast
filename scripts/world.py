"""Source layout -> baked, anchored geometry and matching runtime markers."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
cfg = json.loads((ROOT/'config/map.json').read_text(encoding='utf8'))
identity = [1,0,0,0,1,0,0,0,1]

def part(name, pos, size, rgb, ghost=False, spawn=False, label=None):
    props = dict(CFrame=[*pos,*identity], Size=list(size), Color=[x/255 for x in rgb],
                 Anchored=True, CanCollide=not ghost, Transparency=1 if ghost else 0,
                 Material='SmoothPlastic', TopSurface='Smooth', BottomSurface='Smooth')
    if ghost: props.update(CanQuery=False, CanTouch=False)
    if spawn:
        props.update(Neutral=True, Enabled=True, Duration=0)
    node = dict(Name=name, ClassName='SpawnLocation' if spawn else 'Part', Properties=props)
    if label:
        node['Children']=[dict(ClassName='SurfaceGui',Name='Face',Properties=dict(Face='Back',CanvasSize=[660,150]),
            Children=[dict(ClassName='TextLabel',Name='Label',Properties=dict(
            Size={'UDim2':[[1,0],[1,0]]},BackgroundTransparency=1,TextColor3=[1,1,1],Font='GothamBold',
            TextScaled=True,Text=label))])]
    return node

def group(name,children):
    return dict(Name=name,ClassName='Model',Children=children)

def layout():
    lobby=[part('Floor',[0,-1,0],[88,2,64],[248,218,164]),
           part('Spawn',cfg['lobbySpawn'],[7,.5,5],[255,255,255],True,True)]
    for i,(key,label,color) in enumerate([('easy','쉬움  /  EASY',[82,193,140]),('normal','보통  /  NORMAL',[250,186,65]),('hard','어려움  /  HARD',[232,99,73])]):
        x,z=cfg['gateX'][i],cfg['gateZ']
        lobby.append(part(key,[x,.1,z],[18,.2,13],color))
        lobby.append(part(key+'Sign',[x,4,z-6],[18,4,.4],[42,53,69],label=label))
    for i,(x,z,w,d) in enumerate([(44,0,1,64),(-44,0,1,64),(0,32,88,1),(0,-32,88,1)]):
        lobby.append(part('Rail'+str(i),[x,6,z],[w,12,d],[0,0,0]))
        lobby[-1]['Properties']['Transparency']=1
    world=[group('Lobby',lobby)]
    for key,(ox,oy,oz) in cfg['kitchens'].items():
        cream,orange,steel,ink=(251,232,192),(233,103,46),(170,185,191),(44,51,60)
        room=[]
        def box(name,x,y,z,w,h,d,color=cream,label=None,ghost=False):
            return part(name,[ox+x,oy+y,oz+z],[w,h,d],color,ghost,label=label)
        def mark(name,x,y,z):
            room.append(box(name,x,y,z,.3,.3,.3,ghost=True))
        room.extend([
            box('Floor',0,-1,-3,44,2,36,(224,207,181)),
            box('Ceiling',0,14,-3,44,.6,36),
            box('RearWall',0,7,14.7,44,14,.6),box('Street',0,7,-20.7,44,14,.6,(109,164,180)),
            box('Waiting',0,.02,-15.8,43,.04,9.2,(188,146,106)),
            box('Door',-17,4,-20.25,6,8,.25,ink,'IN  /  입구'),
            box('ExitDoor',17,4,-20.25,6,8,.25,ink,'OUT  /  출구'),
            box('Fascia',0,9,-11.5,43,2,.4,orange,'TOAST RUSH   /   주문 · 픽업'),
            box('Till',-18,2,-10,4,4,3,ink,'ORDER'),
            box('PassEnd',18,2,-10,4,4,3,ink,'PICK UP')])
        mark('Entrance',-17,.05,-19)
        mark('Exit',17,.05,-19)
        for side in (-1,1):
            boxid='West' if side<0 else 'East'
            room.append(box(boxid+'Wall',side*21.7,7,-3,.6,14,36))
            room.append(box(boxid+'Stripe',side*21.32,4,-3,.15,.65,36,orange))
            for j,z in enumerate((-12,1,10)):
                light=box(f'{boxid}Lamp{j}',side*9,13.4,z,11,.3,1.2,(255,248,219))
                light['Properties']['Material']='Neon'
                light['Children']=[dict(ClassName='PointLight',Name='Light',Properties=dict(
                    Range=19,Brightness=.68,Color=[1,.94,.83],Shadows=False))]
                room.append(light)
        for i,x in enumerate((-11,-5,5,11)):
            mark(f'Spawn{i+1:02}',x,3.3,6)
        for i in range(6):
            mark(f'Customer{i+1:02}',-12.5+5*i,.05,-13)
        for grill,x in cfg['grills'].items():
            slots=[box('Surface',x,1.17,0,10.9,2.34,6.5,ink,grill[-1])]
            for i in range(6):
                dx,dz=cfg['slotSpacing']
                slots.append(box(f'Slot{i+1:02}',x+(i%3-1)*dx,2.43,(i//3-.5)*dz,
                                 3.4,.18,3,(84,96,108)))
            slots.append(box('Lip',x,2.55,-3.21,10.9,.46,.14,steel))
            room.append(group(grill,slots))
        for i,id_ in enumerate(cfg['bins']):
            x,z=cfg['supplyPositions'][id_]
            name=('SauceBin_' if id_=='SweetSauce' else 'IngredientBin_')+id_
            room.append(box(name,x,1.28,z,3.32,2.56,3.8,steel))
            for sign in (-1,1):
                room.append(box(name+'Rim'+str(sign),x+sign*1.59,2.69,z,.12,.26,3.8,ink))
        for name,(x,z,label) in cfg['toolRacks'].items():
            room.append(box(name,x,1.2,z,2.3,2.4,2.6,steel,label))
        x,z=cfg['pickupReserve']
        room.append(box('FuturePickup',x,.045,z,4,.09,3,steel,'RESERVED'))
        sizes={'ServeStation':(32,3,3),'WrapStation':(4,2.6,6),'Trash':(3.2,2.8,3.2)}
        colors={'WrapStation':(66,157,155),'Trash':(171,61,48),'ServeStation':orange,
                'RestA':steel,'RestB':steel}
        for name,(x,z) in cfg['stations'].items():
            w,h,d=sizes.get(name,(4.6,2.55,4.3))
            room.append(box(name,x,h/2,z,w,h,d,colors.get(name,(217,161,85))))
        room.append(box('BinOpening',-19,2.81,0,2.7,.04,2.7,ink))
        room.append(box('PaperRack',20.65,1.7,0,.45,3.4,5.8,ink))
        world.append(group(key,room))
    return dict(ClassName='Model',Children=world)

def lua(v):
    if isinstance(v,dict):
        return '{'+','.join('['+lua(k)+']='+lua(t) for k,t in v.items())+'}'
    if isinstance(v,list):
        return '{'+','.join(map(lua,v))+'}'
    return json.dumps(v)

def geometry(world):
    result={}
    def visit(node,path):
        if 'Properties' in node:
            p=node['Properties']
            assert path not in result
            result[path]=(node['ClassName'],p['CFrame'],p['Size'])
            return
        for child in node['Children']:
            visit(child,path+'/'+child['Name'] if path else child['Name'])
    visit(world,'')
    return result

if __name__=='__main__':
    world=layout()
    (ROOT/'src/world.model.json').write_text(json.dumps(world,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    (ROOT/'src/shared/Markers.lua').write_text('-- Generated by scripts/world.py\nreturn {\n'+
        ''.join('    ['+lua(k)+']='+lua(v[1][:3]+list(v[2]))+',\n' for k,v in geometry(world).items())+'}\n')
