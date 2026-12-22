"""Export standalone local-space GLBs, an editable board and a preview before placement."""
from pathlib import Path
import json
exec((Path(__file__).parent/'render.py').read_text().split('assets=models()')[0])
from boutiques import NAMES
for i,name in enumerate(NAMES):
    local=json.loads((TOOLS.parent/'assets'/(name+'.json')).read_text())
    root=bpy.data.objects.new(name,None)
    scene.collection.objects.link(root)
    old=set(scene.objects)
    groups.clear()
    add(local);make_mesh()
    bpy.ops.object.select_all(action='DESELECT')
    for obj in set(scene.objects)-old:
        obj.parent=root
        obj.select_set(True)
    root.select_set(True)
    if args.only!='preview':
        assert bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True)=={'FINISHED'}
    root.location=((i//2-1)*17.84,0,0 if i%2 else 18.23)
    groups.clear()
    add([dict(pos=[0,-.242,0],size=[15.67,.442,11.93],color='FFE8CB',name='Plinth')])
    old=set(scene.objects);make_mesh()
    for obj in set(scene.objects)-old:obj.parent=root
groups.clear()
add([dict(pos=[0,14,-11],size=[145,100,.18],color='FFF5E4')]);make_mesh()
def lamp(kind,where,aim,power):
    bpy.ops.object.light_add(type=kind,location=where)
    obj=bpy.context.object
    obj.rotation_euler=(Vector(aim)-obj.location).to_track_quat('-Z','Y').to_euler()
    obj.data.energy=power
    return obj.data
lamp('SUN',(-22,-56,42),(0,0,16),2.06).angle=.27
lamp('AREA',(4,-22,16),(0,0,15),3780).size=26
bpy.ops.object.camera_add(location=(0,-90,30.6))
cam=scene.camera=bpy.context.object
cam.rotation_euler=(Vector((0,0,16.54))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO';cam.data.ortho_scale=54.4;cam.data.clip_end=500
scene.render.resolution_y=int(args.width*.685)
scene.view_settings.look='AgX - High Contrast'
scene.view_settings.exposure=-.04
scene.render.filepath='//Storefronts.png'
if args.only!='preview':bpy.ops.wm.save_as_mainfile(filepath=str(out/'ToastRush-v0.7.3.blend'))
scene.render.filepath=str(out/'Storefronts.png')
bpy.ops.render.render(write_still=True)
