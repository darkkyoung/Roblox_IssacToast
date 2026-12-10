"""Source layout -> baked, anchored geometry and matching runtime markers."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
cfg = json.loads((ROOT/'config/map.json').read_text(encoding='utf8'))
stores = json.loads((ROOT/'config/stores.json').read_text(encoding='utf8'))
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
    street=cfg['street']
    lobby=[part('Floor',[0,-1,0],[100,2,56],[150,145,140]),
           part('WalkNorth',[0,.06,-10],[98,.12,12],[237,208,169]),
           part('WalkSouth',[0,.06,10],[98,.12,12],[237,208,169]),
           part('Spawn',cfg['lobbySpawn'],[5,.5,4],[255,255,255],True,True)]
    for store in stores:
        i=store['lot'];diff=store['difficulty'];cap=store['capacity'];key=store['storeId']
        x=(i%6-2.5)*street['pitch'];side=-1 if i<6 else 1;z=side*street['rowZ']
        color=street['colors'][('easy','normal','hard').index(diff)]
        def facade(n,dx,y,dz,w,h,d,c):
            return part(n,[x+dx,y,z+side*dz],[w,h,d],c)
        lobby.extend([facade(key,0,3,0,12,6,5,[250,227,187]),
                      facade(key+'Cap',0,6.2,0,12.6,.5,5.8,color),
                      facade(key+'Awning',0,4.4,-3.1,11,.4,2.4,color),
                      facade(key+'Door',3,1.9,-2.57,2.8,3.8,.14,[104,132,132]),
                      facade(key+'Window',-2,2.3,-2.58,5.5,2.2,.16,[115,177,181])])
        capPart=lobby[-4]
        sign=dict(ClassName='SurfaceGui',Name='ShopSign',Properties=dict(Face='Back' if side<0 else 'Front',CanvasSize=[600,50]),
            Children=[dict(ClassName='TextLabel',Name='Nameplate',Properties=dict(Size={'UDim2':[[1,0],[1,0]]},TextScaled=True,
            BackgroundTransparency=1,TextColor3=[1,1,1],Font='GothamBold',Text=f"{store['sign']}  /  TOAST  {cap:02}"))])
        capPart['Children']=[sign]
        for stripe in [-3.5,0,3.5]:
            trim=facade(key+'Trim'+str(stripe),stripe,4.62,-3.1,.78,.06,2.35,[255,233,185])
            trim['Properties'].update(CanCollide=False,CanQuery=False,CanTouch=False);lobby.append(trim)
    for i in range(7):
        x=(i-3)*14
        lobby.append(part('RoadDash'+str(i),[x,.03,0],[5,.06,.28],[255,230,150]))
        for side in [-1,1]:
            lobby.append(part(f'Post{i}_{side}',[x,3,side*8],[.32,6,.32],[62,81,79]))
            lamp=part(f'Lamp{i}_{side}',[x,6.3,side*8],[1.2,.8,1.2],[255,222,155])
            lamp['Properties']['Material']='Neon';lobby.append(lamp)
    for i,(x,z,w,d) in enumerate([(50,0,1,56),(-50,0,1,56),(0,28,100,1),(0,-28,100,1)]):
        wall=part('Rail'+str(i),[x,6,z],[w,12,d],[0,0,0]);wall['Properties']['Transparency']=1;lobby.append(wall)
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
        for i,(x,z) in enumerate(cfg['cookSpawns']):
            mark(f'Spawn{i+1:02}',x,3.3,z)
        for i in range(6):
            mark(f'Customer{i+1:02}',-12.5+5*i,.05,-13)
        def steelbox(name,x,y,z,w,h,d,color=steel,decor=False):
            p=box(name,x,y,z,w,h,d,color)
            p['Properties'].update(Material='Metal',Reflectance=.04)
            if decor:p['Properties'].update(CanCollide=False,CanQuery=False,CanTouch=False)
            return p
        def topmark(p,text,color):
            p['Children']=[dict(Name='Legend',ClassName='SurfaceGui',Properties=dict(Face='Top',
                CanvasSize=[240,150],LightInfluence=.35),Children=[dict(Name='Ink',ClassName='TextLabel',
                Properties=dict(Size={'UDim2':[[1,0],[1,0]]},BackgroundTransparency=1,
                TextColor3=list(color),Font='GothamBold',TextSize=23,TextYAlignment='Bottom',Text=text))])]
            return p
        # One continuous top. Only work surfaces and deliberate hit areas can intercept clicks.
        room.extend([steelbox('Plinth',0,.18,-1.67,21.9,.36,4.58,ink),
                     steelbox('WorkCabinet',0,1.22,-1.67,22.35,1.78,4.75),
                     steelbox('CounterTop',0,2.18,-1.67,22.6,.16,5.08),
                     steelbox('RailBack',0,2.37,-4.16,22.6,.29,.10,steel,True)])
        for i,x in enumerate((-9,-6,-3,0,3,6,9)):
            room.append(steelbox('Drawer'+str(i),x,1.35,.74,2.82,1.10,.09,(136,152,156),True))
            room.append(steelbox('Pull'+str(i),x,1.72,.82,1.12,.07,.14,ink,True))
        for grill,x in cfg['grills'].items():
            slots=[steelbox('Surface',x,2.30,-.98,5.1,.12,3.32,(65,72,74))]
            for i in range(6):
                dx,dz=cfg['slotSpacing']
                tile=steelbox(f'Slot{i+1:02}',x+(i%3-1)*dx,2.375,-.98+(.5-i//3)*dz,1.64,.03,1.49,(65,72,74))
                tile['Properties'].update(CanCollide=False,CanTouch=False,CanQuery=True)
                slots.append(tile)
                # Small engraved corner, not twelve raised tiles.
                slots.append(steelbox(f'Mark{i+1:02}',tile['Properties']['CFrame'][0]-ox-.65,2.366,
                    tile['Properties']['CFrame'][2]-oz+.64,.20,.012,.045,(171,177,167),True))
            slots.append(steelbox('Lip',x,2.32,.74,5.1,.12,.11))
            room.append(group(grill,slots))
        for name,(x,z) in {**{('SauceBin_' if key=='SweetSauce' else 'IngredientBin_')+key:v
                for key,v in cfg['supplyPositions'].items()},**{k:v[:2] for k,v in cfg['toolRacks'].items()}}.items():
            room.append(steelbox(name,x,2.285,z,1.51,.13,1.12,(101,115,119)))
            for sign in (-1,1):
                room.append(steelbox(name+'Rim'+str(sign),x+sign*.74,2.36,z,.045,.07,1.12,steel,True))
        x,z=cfg['pickupReserve']
        room.append(box('FuturePickup',x,.045,z,4,.09,3,steel,'RESERVED'))
        for name,(x,z) in cfg['stations'].items():
            if name=='ServeStation':room.append(box(name,x,1.47,z,32,2.94,3,orange))
            elif name=='Trash':room.append(box(name,x,1.14,z,2.45,2.28,2.45,(143,82,68)))
            else:
                isrest=name.startswith('Rest')
                w,d=(3.2,3.46) if name=='WrapStation' else (2.86,1.77)
                board=box(name,x,2.315,z,w,.11,d,(116,179,169) if isrest else
                    (239,224,184) if name=='WrapStation' else (197,151,102))
                room.append(topmark(board,'PARK' if isrest else 'WRAP' if name=='WrapStation' else 'BUILD',(.16,.23,.22)))
        x,z=cfg['stations']['Trash'];room.append(box('BinOpening',x,2.30,z,2.12,.04,2.12,ink))
        x,z=cfg['stations']['WrapStation'];room.append(steelbox('PaperRack',x+1.3,2.52,z,.20,.48,1.06))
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
    assert len({d['storeId'] for d in stores})==len(stores)==len({d['lot'] for d in stores})
    (ROOT/'src/shared/Stores.lua').write_text('-- Generated from config/stores.json by scripts/world.py.\nlocal list='+lua(stores)+
        '\nlocal byId={}\nfor _,s in ipairs(list) do s.id=s.storeId;byId[s.id]=table.freeze(s) end\nreturn table.freeze({list=table.freeze(list),byId=table.freeze(byId)})\n')
    world=layout()
    (ROOT/'src/world.model.json').write_text(json.dumps(world,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    (ROOT/'src/shared/Markers.lua').write_text('-- Generated by scripts/world.py\nreturn {\n'+
        ''.join('    ['+lua(k)+']='+lua(v[1][:3]+list(v[2]))+',\n' for k,v in geometry(world).items())+'}\n')
