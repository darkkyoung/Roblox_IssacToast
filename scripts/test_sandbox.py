"""Generate deliverables, verify binary + XML contracts, run Luau regression tests."""
from pathlib import Path
import subprocess,tempfile,base64,struct,math,json,re,html
from xml.etree import ElementTree as E
from props import generate,ROOT,B,DEFS
from collections import Counter
def run(*a,**kw):return subprocess.run(a,cwd=ROOT,check=True,**kw)
def attrs(raw):
 b=memoryview(base64.b64decode(raw));i=0
 def num():
  nonlocal i
  n=struct.unpack_from('<I',b,i)[0];i+=4;return n
 def string():
  nonlocal i
  n=num();v=b[i:i+n].tobytes().decode();i+=n;return v
 acc={}
 for _ in range(num()):
  k=string();assert b[i]==2;i+=1;acc[k]=string()
 assert i==len(b);return acc
def props(n):return {p.get('name'):p for p in n.find('Properties')}
def name(n):return props(n)['Name'].text
def children(n):return {name(c):c for c in n.findall('Item')}
def frame(pr):
 p=pr['CFrame'];f=tuple(float(p.find(n).text) for n in 'X Y Z R00 R01 R02 R10 R11 R12 R20 R21 R22'.split())
 assert p.tag=='CoordinateFrame' and all(math.isfinite(i) for i in f) and 'Position' not in pr
 return f
def parse(file):
 # rbxmk 0.9.1 without a reflection descriptor writes binary properties as XML
 # strings (including illegal numeric XML character refs). Normalize the *reader
 # output*, losslessly, for these two fields only; never modify either place.
 if file.name=='decoded.rbxlx':
  def binary(match):
   raw=re.sub(r'&#([0-9]+);|&(?:lt|gt|amp|quot|apos);',lambda t:chr(int(t[1])) if t[1] else html.unescape(t[0]),match[2])
   return '<BinaryString name="'+match[1]+'">'+base64.b64encode(raw.encode('latin1')).decode()+'</BinaryString>'
  text=re.sub(r'<string name="(Tags|AttributesSerialize)">(.*?)</string>',binary,file.read_bytes().decode('utf8'),flags=re.S)
  tree=E.ElementTree(E.fromstring(text))
 else:tree=E.parse(file)
 m={}
 for model in tree.findall('.//Item[@class="Model"]'):
  p=props(model);assert base64.b64decode(p['Tags'].text)==b'ToastStation'
  a=attrs(p['AttributesSerialize'].text);ch=children(model);assert p['PrimaryPart'].text==ch['Pivot'].get('referent')
  assert ch['Pivot'].get('class')=='Part' and ch['Visual'].get('class')=='Folder'
  pivot=frame(props(ch['Pivot']));slots={}
  for k,v in children(ch['Slots']).items():
   q=props(v);assert q.get('CanQuery') is None or q['CanQuery'].text=='true'
   marker=children(v)['InteractionTarget'];assert marker.get('class')=='Attachment'
   slots[k]=(frame(q),frame(props(marker)))
  parts={}
  for node in model.findall('.//Item'):
   if node.get('class') not in ('Part','SpawnLocation'):continue
   q=props(node);assert q['Anchored'].text=='true';c=frame(q);v=q['size'] if 'size' in q else q['Size']
   parts.setdefault(name(node),[]).append((c,tuple(float(v.find(n).text) for n in ['X','Y','Z'])))
  assert a['StationId'] not in m
  m[a['StationId']]=(a,pivot,slots,{k:sorted(v) for k,v in parts.items()})
 return tree,m
def inspect():
 _,lib=parse(B/'FunctionalProps.rbxmx');assert {d[0] for d in DEFS}==lib.keys()
 assert len(lib['Griddle'][2])==12 and len(lib['TransferTable'][2])==2
 for k in lib:assert parse(B/'props'/(k+'.rbxmx'))[1]=={k:lib[k]}
 def norm(a):
  if isinstance(a,(float,int)):return round(a,4)
  if isinstance(a,(list,tuple)):return [norm(x) for x in a]
  if isinstance(a,dict):return {k:norm(v) for k,v in a.items()}
  return a
 with tempfile.TemporaryDirectory(dir=B,prefix='tmp') as tmp:
  out=Path(tmp)/'decoded.rbxlx'
  run('rbxmk','run','scripts/decode.lua',str(B/'ToastRush-P1F-Sandbox.rbxl'),str(out))
  for path in (out,B/'ToastRush-P1F-Sandbox.rbxlx'):
   tree,m=parse(path);assert norm(lib)==norm(m)
   top=children(tree.getroot());world=children(top['Workspace'])
   assert set(world)-{'Terrain','Camera'}=={'Baseplate','FunctionalProps'}
   frame(props(world['Baseplate']));assert props(world['Baseplate'])['Anchored'].text=='true'
   code=[n for n in tree.findall('.//Item') if n.get('class') in ('Script','LocalScript','ModuleScript')]
   assert [n.get('class') for n in code].count('LocalScript')==[n.get('class') for n in code].count('Script')==1
   def paths(d):
    if isinstance(d,dict):
     for k,v in d.items():
      if k=='$path':
       a=ROOT/v
       if a.suffix=='.lua':yield a
       elif a.is_dir():yield from a.glob('*.lua')
      else:yield from paths(v)
   expected=Counter(p.read_text() for p in paths(json.loads((ROOT/'sandbox.project.json').read_text())))
   source=json.loads(Path(str(out)+'.json').read_text()) if path==out else [props(n)['Source'].text for n in code]
   assert expected==Counter(source)
  print(f'PASS RBXL independently decoded and RBXLX: {len(lib)} tagged models, {sum(len(d[2]) for d in lib.values())} local markers, {len(source)} exact script bodies; no legacy entry or lobby. Library and each individual model agree.',flush=True)
 return lib
def main():
 if not __debug__:raise RuntimeError('Assertions required')
 generate();files=list((ROOT/'sandbox').glob('*/*.lua'))
 run('luau-analyze',*files)
 for f in files:run('luau-compile',f,stdout=subprocess.DEVNULL)
 for ext in ('rbxl','rbxlx'):run('rojo','build','sandbox.project.json','-o',str(B/('ToastRush-P1F-Sandbox.'+ext)))
 lib=inspect()
 # Tests use metadata read from the actual model library (already compared with both places).
 from world import lua
 fixture=[]
 for id,(a,pivot,slots,_) in sorted(lib.items()):
  fixture.append('{attrs='+lua(a)+',pivot='+lua(list(pivot[:3]))+',slots='+lua({k:list(s[0][:3]) for k,s in slots.items()})+'}')
 test=ROOT/'tests/_generated_props.luau'
 try:
  server=(ROOT/'sandbox/server/Start.server.lua').read_text()
  index=(ROOT/'sandbox/client/PropIndex.lua').read_text()
  test.write_text('local function startServer(game,workspace,script,require,Instance,task,warn)\n'+server+'\nend\n'+
    'local function clientIndex(workspace)\n'+index+'\nend\nlocal fixture={'+','.join(fixture)+'}\n'+(ROOT/'tests/props.luau').read_text());run('luau',str(test))
 finally:test.unlink(missing_ok=True)
if __name__=='__main__':main()
