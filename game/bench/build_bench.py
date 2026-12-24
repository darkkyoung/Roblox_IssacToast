"""python3 game/bench/build_bench.py [Luau executable] on Linux with liblz4.
Reads both checked-in RBXLs and companion XMLs in their Play ZIPs. No base edits.
"""
from pathlib import Path
import sys,hashlib,zipfile,subprocess,tempfile
from xml.etree import ElementTree as ET
here=Path(__file__).resolve().parent
game=here.parent
sys.path.insert(0,str(game/'tools'))
from repack import inventory,chunk,u,label,strings,pack,chunks
def sha(data):return hashlib.sha256(data).hexdigest()
def checked(file,hashes):
    data=file.read_bytes()
    assert sha(data)==hashes[file.name]
    return data

def make(tag,vm):
    name='ToastRush-v0.8.0-'+tag
    hashes={k:h for h,k in (line.split() for line in (game/f'SHA256SUMS-v0.8.0-{tag}.txt').read_text().splitlines())}
    f=game/'build'/(name+'.rbxl')
    play=game/'build'/(name+'-Play.zip')
    src=checked(f,hashes)
    checked(play,hashes)
    with zipfile.ZipFile(play) as z:
        xml=z.read(name+'.rbxlx')
    assert sha(xml)==hashes[name+'.rbxlx']
    tree=ET.fromstring(xml)
    data,ids,members,props,paths,_=inventory(f)
    assert props['LocalScript','Name']==['Main']
    before=props['LocalScript','Source'][0]
    assert ('local Scenery=' in before)==(tag=='p2')
    assert not 'TRBENCH1' in before
    tail=(here/'Recorder.luau').read_text()
    after=before+tail
    scripts=[s for s in tree.iter('Item') if s.get('class')=='LocalScript']
    assert len(scripts)==1
    node=scripts[0].find('Properties/*[@name="Source"]')
    assert node.text==before
    node.text=after
    with tempfile.TemporaryDirectory() as tmp:
        main=Path(tmp)/'Main.luau'
        main.write_text(after)
        if Path(vm).name=='runner':subprocess.run([vm,main,'compile'],check=True)
        else:subprocess.run([vm,main],stdout=subprocess.DEVNULL,check=True)
    out=game/'build'/(name+'-Bench-v1.rbxl')
    result=bytearray(src[:32])
    for t,b,raw in data:
        if t==b'PROP' and ids[u(b)]=='LocalScript' and label(b)=='Source':
            value=after.encode()
            raw=chunk(t,b[:9+u(b,4)]+pack(len(value))+value)
        result.extend(raw)
    out.write_bytes(result)
    xt=out.with_suffix('.rbxlx')
    ET.ElementTree(tree).write(xt,encoding='utf-8')
    output=ET.parse(xt)
    assert output.find('.//Item[@class="LocalScript"]/Properties/*[@name="Source"]').text==after
    changed=0
    for (t,b,raw),(tt,bb,rr) in zip(data,chunks(out),strict=True):
        if raw==rr:continue
        assert t==tt==b'PROP' and ids[u(bb)]=='LocalScript' and label(bb)=='Source'
        assert strings(bb)==[after]
        changed+=1
    assert changed==1 and result[:32]==src[:32]
    assert inventory(out)[4]==paths
    print('PASS',tag,len(paths),'instance paths, compiled Main, one binary chunk changed, XML & binary sources match, recorder',sha(tail.encode()))
    print(sha(result),out.name)
    return out,xt

if __name__=='__main__':
    if not __debug__:raise RuntimeError('Enable assertions')
    for tag in ('p1','p2'):make(tag,sys.argv[1] if len(sys.argv)>1 else 'luau-compile')
