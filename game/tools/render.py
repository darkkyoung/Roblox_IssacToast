"""Render the generated part geometry in Blender. Preview stills, no game HUD.
From the package root, using the official Blender 4.3.2 build with OIDN:
blender -b --factory-startup -t 8 -P tools/render.py -- --width 1600 --samples 18
"""
import argparse
from math import pi, radians, sin, cos, tan
from pathlib import Path
import sys
import bpy
import _cycles
from mathutils import Vector, Matrix
TOOLS=Path(__file__).resolve().parent
sys.path.insert(0,str(TOOLS))
import world
from street import street,Z
from models import models,LAYER

parser=argparse.ArgumentParser()
parser.add_argument('--font',default='')
parser.add_argument('--width',type=int,default=1600)
parser.add_argument('--samples',type=int,default=18)
parser.add_argument('--dest',default=str(TOOLS.parent/'preview'))
parser.add_argument('--only',default='both')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
out=Path(args.dest).resolve()
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.device='CPU'
scene.cycles.samples=args.samples
scene.cycles.max_bounces=4
scene.cycles.diffuse_bounces=3
scene.cycles.glossy_bounces=2
scene.cycles.use_denoising=getattr(_cycles,'with_openimagedenoise',False)
scene.cycles.use_adaptive_sampling=True
scene.cycles.sample_clamp_indirect=1.3
scene.cycles.sample_clamp_direct=3
scene.cycles.adaptive_threshold=.025
scene.render.resolution_x=args.width
scene.render.resolution_y=args.width*9//16
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGB'
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=-.16
scene.world=bpy.data.worlds.new('Morning')
scene.world.use_nodes=True
bg=scene.world.node_tree.nodes.get("Background")
bg.inputs[0].default_value=(.74,.88,1.,1)
bg.inputs[1].default_value=.94

W=Matrix.Rotation(pi/2,3,'X')
def pos(p):
    return W@Vector(p)
def rot(r):
    a,b,c=map(radians,r)
    return Matrix.Rotation(a,3,'X')@Matrix.Rotation(b,3,'Y')@Matrix.Rotation(c,3,'Z')

def primitive(kind):
    if kind=='Block':
        v=[(x,y,z) for z in (-.5,.5) for x,y in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]]
        f=[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)]
    else:
        n=28
        ring=[(cos(a*pi*2/n)*.5,sin(a*pi*2/n)*.5) for a in range(n)]
        if kind=='Cylinder':
            v=[(x,y,z) for x in (-.5,.5) for y,z in ring]
            f=[tuple(reversed(range(n))),tuple(range(n,n*2))]
            f+=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        else:
            v=[(-.5,0,0)]
            for j in range(1,14):
                angle=j*pi/14
                v.extend([(-.5*cos(angle),y*sin(angle),z*sin(angle)) for y,z in ring])
            v.append((.5,0,0))
            f=[]
            for i in range(n):
                ii=(i+1)%n
                f.append((0,1+ii,1+i))
                for j in range(12):
                    a=1+n*j
                    f.append((a+i,a+ii,a+ii+n,a+i+n))
                f.append((1+n*12+i,1+n*12+ii,len(v)-1))
    return [Vector(p) for p in v],f
geo={k:primitive(k) for k in ('Ball','Block','Cylinder')}
groups={}
in_view=False
def add(ps,offset=(0,0,0),angles=(0,0,0),scale=1.):
    M=rot(angles) if not isinstance(angles,Matrix) else angles
    tb=pos(offset)
    for p in ps:
        tr=p.get('transparency',0)
        if tr>.99: continue
        key=(p['color'],p.get('material','SmoothPlastic'),tr,in_view)
        verts,faces,smooth=groups.setdefault(key,([],[],[]))
        basis=W@M@rot(p.get('rot',(0,0,0)))@Matrix.Diagonal(Vector(p['size'])*scale)
        center=tb+W@M@(Vector(p['pos'])*scale)
        shape=p.get('shape','Block')
        v,f=geo[shape]
        start=len(verts)
        if shape=='Ball': smooth.extend(range(len(faces),len(faces)+len(f)))
        verts.extend(center+basis@a for a in v)
        faces.extend(tuple(i+start for i in face) for face in f)

def make_mesh():
    for (hexcol,mat,tr,is_arm),(vs,fs,smooth) in groups.items():
        color=tuple((v/255/12.92 if v<11 else ((v/255+.055)/1.055)**2.4) for v in bytes.fromhex(hexcol))+(1.,)
        name=("FirstPerson" if is_arm else "")+mat+'_'+hexcol
        data=bpy.data.meshes.new(name)
        data.from_pydata(vs,[],fs)
        data.update()
        for i in smooth:data.polygons[i].use_smooth=True
        obj=bpy.data.objects.new(name,data)
        scene.collection.objects.link(obj)
        m=bpy.data.materials.new(name)
        m.use_nodes=True
        p=m.node_tree.nodes.get("Principled BSDF")
        p.inputs['Base Color'].default_value=color
        p.inputs['Roughness'].default_value={'Metal':.34,'Wood':.64,'Glass':.12}.get(mat,.52)
        p.inputs['Metallic'].default_value=.55 if mat=='Metal' else 0.
        p.inputs['Specular IOR Level'].default_value=.32
        if mat=='Neon':
            p.inputs['Emission Color'].default_value=color
            p.inputs['Emission Strength'].default_value=2.5
        p.inputs['Alpha'].default_value=1.-tr
        data.materials.append(m)

assets=models()
def asset(name,at,angle=(0,0,0),scale=1.):
    add(assets[name],at,angle,scale)
def stack(x,y,z,items,angles=None):
    for i,n in enumerate(items):
        asset(n,(x,y,z),(0,(angles or [0]*len(items))[i],0))
        y+=LAYER[n.rstrip("123")] if n not in ('Parcel','SauceBottle') else .83

if args.only.startswith("hall"):
    from venues import venue,positions,plans
    from pantry import props
    assets.update(props())
    n=int(args.only[-1])
    w,d,pitch,row=plans[n]
    exterior="front" in args.only
    parts=venue(n)
    if not exterior:
        parts=[p for p in parts if p["name"] not in ("Ceiling","Roof","StripLight","Panel","Drop","Shade","Globe","Rim","Interior","Cap") and p["group"] not in ("FrontSign","Sidewalk","Storefront") and not(p['group']=='Walls' and p['pos'][1]>4)]
    add(parts)
    for j,(x,z) in enumerate(positions(n)):
        if j==0 or j==2 and n==4:asset('ChillerDoor',(x+12.71,0,z+.25))
        for i,k in enumerate(('Bread','Egg','Ham','Cheese','SauceBottle','Bacon','Cabbage','Pickle')):
            stack(x-6.3+1.8*i,3.353,z-2.45,[k]*(1 if i==4 else 2))
        for i,k in enumerate(('Bread1','Egg1','Bacon2','Bread2')): asset(k,(x-3.36+1.64*(i%2),3.41,z+(-.56 if i<2 else 1.13)))
        asset('Parcel',(x+3.65,3.41,z+1.13))
    for j,x in enumerate(([pitch/2] if n==2 else [0,pitch])):asset('Guest'+str(j+1),(x,0,12.95))
    make_mesh()
    if exterior:
        bpy.ops.object.text_add(location=pos((pitch/2,12.44,22.76)),rotation=(pi/2,0,0))
        t=bpy.context.object.data;t.body="TOAST RUSH";t.align_x='CENTER';t.align_y='CENTER';t.size=2.06;t.extrude=.043
else:
    board=args.only.lower()=='board'
    battle=args.only.lower()=='battle'
    facade=args.only.lower() in ('solo','coop')
    if board or battle or facade or args.only.lower()=='street':
        scene.cycles.max_bounces=2
        scene.cycles.diffuse_bounces=1
        lane=street()
        for part in lane:
            part['pos'][2]-=Z
        for part in lane:
            if part['name']=='Paper':
                # Empty Studio board before any result, using the live panel's initial copy.
                g=part['group'];d=-1 if g=='BoardBattle' else 1
                x,y,z=part['pos']
                for j in range(10):
                    lane.append(dict(name='Text',pos=[x-d*6.09,11.82-j*1.025,z+d*.16],size=[.53,.62,.01],color='44332B',label=str(j+1),front=d<0))
                lane.append(dict(name='Text',pos=[x,12.97,z+d*.14],size=[13,.92,.07],color='156159',label={'BoardTeam':'협동 2인 · 쉬움','BoardBattle':'1 vs 1 배틀','BoardSolo':'싱글 · 쉬움'}[g],front=d<0))
                lane.append(dict(name='Text',pos=[x-d*2.2,11.82,z+d*.16],size=[6.6,.53,.01],color='44332B',label='첫 기록을 기다려요',front=d<0))
        add([p for p in lane if p['name']!='Text' or p['size'][0]>8])
        make_mesh()
        font=bpy.data.fonts.load(args.font)
        for part in lane:
            if 'label' not in part:continue
            curve=bpy.data.curves.new('Lettering','FONT')
            curve.body=part['label']
            if part['name']=='Text' and part['size'][0]<8:
                ink=bpy.data.materials.new('Printed');ink.diffuse_color=(.15,.08,.04,1)
                curve.materials.append(ink)
            curve.font=font
            curve.align_x='CENTER'
            curve.align_y='CENTER'
            obj=bpy.data.objects.new('Sign',curve)
            scene.collection.objects.link(obj)
            obj.location=pos(part['pos'])+pos((0,0,-.125 if part.get("front") else .125))
            if part.get("front"):obj.rotation_euler[2]=pi
            obj.rotation_euler[0]=radians(90)
            bpy.context.view_layer.update()
            obj.scale*=min(part['size'][0]*.9/obj.dimensions.x,part['size'][1]*.71/obj.dimensions.y)
        cam=bpy.data.cameras.new('Market')
        obj=bpy.data.objects.new('Market',cam)
        scene.collection.objects.link(obj)
        obj.location=pos((0,11,30) if battle else (0,15.8,67))
        obj.rotation_euler=(pos((0,16.5,82) if battle else (0,10.8,3))-obj.location).to_track_quat('-Z','Y').to_euler()
        cam.lens=18 if battle else 14.34
        if args.only.lower()=="street":scene.render.resolution_y=int(args.width*.391)
        if facade:
            x=31 if args.only.lower()=='coop' else -31
            obj.location=pos((x+.32,8.92,23.24))
            obj.rotation_euler=(pos((x,7.83,1.28))-obj.location).to_track_quat('-Z','Y').to_euler()
            cam.lens=14.21
            scene.render.resolution_y=int(args.width*.453)
        if board:
            obj.location=pos((-56,10.72,22.48))
            obj.rotation_euler=(pos((-61,10.35,7))-obj.location).to_track_quat('-Z','Y').to_euler()
            cam.lens=13.3
        scene.camera=obj
        sun=bpy.data.lights.new('Day','SUN')
        sun.energy=3.3;sun.angle=.14;sun.color=(1,.88,.74)
        src=bpy.data.objects.new('Sun',sun)
        scene.collection.objects.link(src)
        src.rotation_euler=pos((-.37,-.79,.6 if battle else -.72)).to_track_quat('-Z','Y').to_euler()
        scene.view_settings.look="AgX - High Contrast"
        bg.inputs[0].default_value=(.34,.72,1.18,1)
        bg.inputs[1].default_value=1.16
        scene.render.filepath=str(out/(args.only.title()+'.png' if facade else 'Board.png' if board else 'Battle.png' if battle else 'Street.png'))
        bpy.ops.render.render(write_still=True)
        sys.exit(0)
    from pantry import cabinet,props,slots
    assets.update(props())
    add(world.world())
    if args.only.lower() in ("pantry","prep"):
        asset('ChillerDoor',(12.71,0,.25),(0,99,0))
        for k,p in slots():asset("Raw"+k,p)
        asset("CutCabbage",(6.12,3.415,1.13))
        asset("PrepKnife",(6.2,4.28,1.07),(7,7,-14))
    else:asset('ChillerDoor',(12.71,0,.25))
    for i,n in enumerate(('Bread','Egg','Ham','Cheese','SauceBottle','Bacon','Cabbage','Pickle')):
        count=(3,2,3,3,1,3,3,3)[i]
        stack(-6.3+1.8*i,3.353,-2.45,[n]*count,[-2.865,3.724,-2.865][:count])
    for j,n in enumerate(('Egg1','Ham2','Bread',None,'Egg','Bacon2','Bread2',None)):
        if n: asset(n,(-3.36+1.64*(j%4),3.41,(-.56,1.13)[j//4]),(0,[3,-3,2,0,-4,2,0,0][j],0))
    stack(-5.8,3.41,-.56,['Bread2','Egg2','Ham2','Cheese','Sauce','Bread2'],[-2.58,4.53,-2.58,4.53,-2.58,4.53])
    stack(-5.8,3.41,1.13,['Bread2','Bacon2','Cheese','Sauce'],[-2.58,4.53,-2.58,4.53])
    asset('Parcel',(3.65,3.41,-.56))
    for sign in (1,-1):
        add([dict(name='Mold',pos=(-3.36,3.525,1.13+sign*.685),size=(1.38,.21,.036),color='AEAA97'),
             dict(name='Mold',pos=(-3.36+sign*.685,3.525,1.13),size=(.036,.21,1.39),color='D2D0BF')])
    asset('Guest2',(0,0,12.95))
    asset('Guest4',(-4.8,0,12.95))
    asset('Parcel',(-.83,3.18,10.60),(0,167,0))
    
    # Lift a slice on the turner. All coordinates here are still Y-up.
    in_view=True
    base=Vector((1.73,3.66,.94))
    tool=rot((-11,19,0))
    asset('Spatula',base,tool)
    asset('Bread1',(1.41,4.20,1.08),(-2,5,29))
    hand=base+tool@Vector((0,.37,1.72))
    right=tool@rot((-12.6,0,10.3))
    asset('Glove',hand,right)
    other=Vector((-4.42,3.88,2.82))
    left=rot((10.9,-14.32,1.72))
    asset('Glove',other,left)
    def sleeve(start,end):
        delta=Vector(end)-start
        direction=Vector((0,0,1)).rotation_difference(delta.normalized()).to_matrix()
        add([dict(name='Forearm',pos=(0,0,delta.length*.50),size=(.48,.45,delta.length),
                  shape='Block',color='265F5A')],start,direction)
    sleeve(hand+right@Vector((0,.17,.32)),(3.2,5.28,7.76))
    sleeve(other+left@Vector((0,.17,.32)),(-3.2,5.28,7.76))
    make_mesh()
    
def light(name,place,target,energy,size,col=(1.,.91,.78),style='AREA'):
    bulb=bpy.data.lights.new(name,style)
    bulb.energy=energy
    bulb.color=col
    if style=='AREA':
        bulb.shape='DISK'
        bulb.size=size
    else: bulb.angle=radians(size)
    obj=bpy.data.objects.new(name,bulb)
    scene.collection.objects.link(obj)
    obj.location=pos(place)
    obj.rotation_euler=(pos(target)-pos(place)).to_track_quat('-Z','Y').to_euler()
    return obj
light("Sun",(12,15,32),(-7,0,12),2.1,7,(1,.87,.695),'SUN')
if args.only.startswith("hall"):
    x=pitch/2
    light('Fill',(x,24,6),(x,3,3),5600,24,(1,.97,.9))
    if exterior:
        light('Sign',(x,9,39),(x,10,22),3800,26,(1,.97,.9))
    else:
        scene.render.resolution_y=int(args.width*.79)
    cam=bpy.data.cameras.new('Preview')
    eye=bpy.data.objects.new('Preview',cam)
    scene.collection.objects.link(eye);scene.camera=eye
    cam.type='ORTHO';cam.ortho_scale=w+7
    eye.location=pos((x,72,22-d/2+0.01));eye.rotation_euler=(0,0,0)
    if exterior:
        cam.type='PERSP';cam.lens=29
        eye.location=pos((x+9,14.5,50))
        eye.rotation_euler=(pos((x+1,8,22))-eye.location).to_track_quat('-Z','Y').to_euler()
        cam.lens=15.6
    scene.render.filepath=str(out/(args.only+'.png'))
    bpy.ops.render.render(write_still=True)
    sys.exit(0)
light("WorkLamp",(-4,9,1.9),(-.7,3,-.6),790,5.5,(1.,.897,.775))
light("RimLamp",(6,8.9,-2),(1,3.4,.8),485,4.2,(.88,.96,1))
light("UnderShelf",(0,6.34,-2.6),(0,3,-3.5),90,3.5,(1,.797,.56))
light("Bounce",(3,10,5),(0,3,9),690,6,(.795,.92,1))
light("Window",(-4,9,15),(-1,3,10),1100,5,(1,.87,.706))
light("Customers",(-3.5,6.8,8),(-2,3.7,13),330,4.8,(1,.94,.88))
cam=bpy.data.cameras.new("Preview")
eye=bpy.data.objects.new("Preview",cam)
scene.collection.objects.link(eye)
scene.camera=eye
cam.sensor_fit='VERTICAL'
cam.sensor_height=24
def shoot(name,place,target,fov,aperture):
    if args.only.lower() not in (name.lower(),'both'):return
    for o in scene.objects:
        if o.name.startswith('FirstPerson'):o.hide_render=(name=='Service')
    eye.location=pos(place)
    eye.rotation_euler=(pos(target)-pos(place)).to_track_quat('-Z','Y').to_euler()
    cam.lens=cam.sensor_height/(2*tan(radians(fov)/2))
    cam.dof.use_dof=True
    cam.dof.focus_distance=(pos(place)-pos(target)).length
    cam.dof.aperture_fstop=aperture
    scene.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
shoot('Cooking',(0,10.77,6.68),(0,3.4,-.48),53,1.1)
shoot('Service',(-.55,5.79,4.37),(-2.35,3.87,12.65),43,.59)

light("Chiller",(10.3,5.6,2.45),(11,4,-.65),205,3,(.81,.98,1))
shoot('Pantry',(7.6,5.81,10.67),(10,4.26,0),46,8)
shoot('Prep',(4.5,6.72,4.42),(6.09,3.89,1.12),32,5)
