"""Author the display layout only. Cooking discovers tagged instances, never these coordinates."""
from pathlib import Path
from xml.etree import ElementTree as E
import base64,struct,itertools,math,json
ROOT=Path(__file__).resolve().parents[1]; B=ROOT/'build'; serial=itertools.count()
DEFS=[
 ('Griddle','grill','',0,0),('BreadDispenser','bin','Bread',-10,2),
 ('HamDispenser','bin','Ham',-10,-3),('EggBatterDispenser','bin','Batter',-6,-8),
 ('CheeseDispenser','bin','Cheddar',1,-8),('SauceDispenser','bin','SweetSauce',6,-8),
 ('GreaserRack','bin','Greaser',-5,5),('MoldRack','bin','EggMold',1,5),
 ('AssemblyStation','prep','',10,0),('WrappingStation','wrap','',16,-1),
 ('TransferTable','rest','',10,6),('TrashBin','trash','',17,6),
 ('ServingCounter','serve','',16,-10),('CustomerSpawn','customer_spawn','',23,-19),
 ('CustomerQueue','customer_queue','',20,-16),('CustomerHandoff','handoff','',16,-13),
 ('PlayerSpawn','player_spawn','',-5,10)]
CAP={'grill':'Place Flip Pick Rest Grease Mount Pour Unmold Stack ApplySauce','prep':'Stack ApplySauce Rest Pick',
 'wrap':'Rest Wrap Pick','rest':'Rest Pick','trash':'Discard','serve':'Serve','handoff':'Serve',
 'customer_spawn':'Route','customer_queue':'Route','player_spawn':'Spawn'}
def prop(p,cls,n,v):return E.SubElement(p,cls,name=n) if v is None else txt(E.SubElement(p,cls,name=n),v)
def txt(p,v):p.text=str(v);return p
def item(parent,cls,n):
 node=E.SubElement(parent,'Item',{'class':cls,'referent':'RBX'+str(next(serial))})
 p=E.SubElement(node,'Properties');prop(p,'string','Name',n);return node,p
def attrs(p,data):
 def st(s):b=s.encode();return struct.pack('<I',len(b))+b
 b=struct.pack('<I',len(data))+b''.join(st(k)+b'\x02'+st(v) for k,v in sorted(data.items()))
 prop(p,'BinaryString','AttributesSerialize',base64.b64encode(b).decode())
def cf(p,n,x,y,z):
 f=prop(p,'CoordinateFrame',n,None)
 for key,v in zip('X Y Z R00 R01 R02 R10 R11 R12 R20 R21 R22'.split(),[x,y,z,1,0,0,0,1,0,0,0,1]):txt(E.SubElement(f,key),v)
def build_model(root,d):
 name,kind,ing,ox,oz=d;m,p=item(root,'Model',name)
 caps=CAP.get(kind,'Take ReturnTool' if ing in ('Greaser','EggMold') else 'Take')
 attrs(p,dict(StationId=name,StationType=kind,Capabilities=caps,**({'IngredientId':ing} if ing else {}),**({'ProductId':'ham_cheese'} if kind in ('serve','handoff') else {})))
 prop(p,'BinaryString','Tags',base64.b64encode(b'ToastStation').decode())
 visual,_=item(m,'Folder','Visual');slots,_=item(m,'Folder','Slots')
 def part(folder,n,x,y,z,w,h,l,rgb,*,collision=False,query=False,trans=0,cls='Part',ball=False):
  obj,pr=item(folder,cls,n);cf(pr,'CFrame',x+ox,y,z+oz)
  size=prop(pr,'Vector3','size',None)
  for ax,v in zip('XYZ',(w,h,l)):txt(E.SubElement(size,ax),v)
  prop(pr,'Color3uint8','Color3uint8',0xff000000+int(rgb,16))
  for k,v in [('Anchored',True),('CanCollide',collision),('CanTouch',False),('CanQuery',query or collision),('CastShadow',trans<1)]:prop(pr,'bool',k,str(v).lower())
  prop(pr,'float','Transparency',trans);prop(pr,'token','Material',1088 if n in ('Steel','Body','Rim') else 272)
  if cls=='SpawnLocation':prop(pr,'int','Duration',0);prop(pr,'bool','Neutral','true')
  if ball:prop(pr,'token','shape',0)
  return obj
 pivot=part(m,'Pivot',0,0,0,.15,.15,.15,'ffffff',trans=1)
 prop(p,'Ref','PrimaryPart',pivot.get('referent'))
 def slot(i,x,y,z,w,l):
  n='Slot%02d'%i;ob=part(slots,n,x,y,z,w,.07,l,'8e9b9c' if kind=='grill' else 'eee2bc',query=True,trans=.88 if kind=='grill' else .94)
  _,ap=item(ob,'Attachment','InteractionTarget');cf(ap,'CFrame',0,.035,0)
 def box(n,x,y,z,w,h,l,c,**kw):return part(visual,n,x,y,z,w,h,l,c,query=True,**kw)
 if kind=='grill':
  box('Steel',0,1.16,0,10.8,2.32,3.7,'95a3a7',collision=True)
  box('Plancha',0,2.38,0,10.72,.12,3.62,'3b454b',collision=True)
  for i in range(12):slot(i+1,((i%6)-2.5)*1.77,2.475,(.5-i//6)*1.72,1.74,1.68)
 elif kind in ('customer_spawn','customer_queue','handoff','player_spawn'):
  if kind=='player_spawn':box('Spawn',0,.10,0,4,.2,4,'66b99d',cls='SpawnLocation',collision=True)
  else:box('MarkerPad',0,.055,0,2.4,.11,2.4,{'customer_spawn':'acd3cb','customer_queue':'e8b168','handoff':'60a69d'}[kind])
  slot(1,0,.24 if kind=='player_spawn' else .15,0,2.4,2.4)
 else:
  w={'prep':4,'wrap':3.8,'serve':5.8,'rest':4.8,'trash':2}.get(kind,2.8);depth=2.2
  box('Body',0,1,0,w-.12,2,depth-.12,'8c999d',collision=True)
  col={'prep':'c79566','wrap':'ded4ae','rest':'70b5a4','trash':'713f38','serve':'d29262'}.get(kind,'46515a')
  box('Top',0,2.05,0,w,.10,depth,col,collision=True)
  if kind=='rest':
   for i in range(2):slot(i+1,(i-.5)*2.36,2.14,0,2.25,2.1)
  else:slot(1,0,2.14,0,w-.12,depth-.1)
  if kind=='bin':
   palette={'Bread':'e1b270','Ham':'e0979d','Batter':'f5bb41','Cheddar':'f39e27','SweetSauce':'ead792','Greaser':'f5d561','EggMold':'a6b2b7'}
   # Sample stays inside this instance's Visual folder, follows its pivot and is a click target via ancestry.
   c=palette[ing]
   if ing=='EggMold':
    for sign in [-1,1]:
     box('Rim',sign*.64,2.29,0,.09,.28,1.35,c)
     box('Rim',0,2.29,sign*.63,1.33,.28,.09,c)
   elif ing in ('Batter','SweetSauce'):
    box('Jar',0,2.52,0,.83,.8,.72,c);box('Cap',0,2.98,0,.65,.16,.57,'eee9d4')
   else:
    for j in range(1 if ing=='Greaser' else 3):
     box('Sample',j*.035,2.2+j*.12,0,1.35,.12,1.12,c,ball=ing=='Ham')
   for i in [-1,1]:box('Edge',i*(w/2-.06),2.17,0,.1,.13,depth,'bfc9c8')
  elif kind=='wrap':
   for j in range(3):box('Paper',.8,2.14+j*.045,-.45,1.0,.035,.72,'fff1db')
  elif kind=='trash':box('Opening',0,2.13,0,1.54,.05,1.64,'2d3232')
 return m
def doc():return E.Element('roblox',version='4')
def save(root,path):
 path.parent.mkdir(exist_ok=True,parents=True);E.indent(root);E.ElementTree(root).write(path,encoding='utf-8',xml_declaration=True)
def generate():
 root=doc();folder,_=item(root,'Folder','FunctionalProps')
 for d in DEFS:
  m=build_model(folder,d);single=doc();single.append(m);save(single,B/'props'/(d[0]+'.rbxmx'))
 save(root,B/'FunctionalProps.rbxmx')
if __name__=='__main__':generate()
