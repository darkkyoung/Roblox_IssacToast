"""Script-only update of the hash-pinned v0.8.0 Place pair. Python 3.10+, liblz4.
Run: python tools/repack.py /path/to/unpacked/ToastRush-v0.8.0.rbxl
No geometry or non-script property editing. Fails on unexpected inputs.
"""
import ctypes as ct
import hashlib
import struct
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

lib=ct.CDLL('liblz4.so.1')
def chunks(f):
    b=f.read_bytes()
    o=32
    while o<len(b):
        t,c,u,r=struct.unpack_from('<4sIII',b,o)
        j=o+16
        end=j+(c or u)
        raw=b[j:end]
        if c and raw.startswith(bytes.fromhex('28b52ffd')):
            import zstandard
            raw=zstandard.ZstdDecompressor().decompress(raw,max_output_size=u)
        elif c:
            v=ct.create_string_buffer(u)
            assert lib.LZ4_decompress_safe(raw,v,c,u)==u
            raw=v.raw
        assert len(raw)==u and not r
        yield t,raw,b[o:end]
        o=end

def u(b,i=0):return struct.unpack_from('<I',b,i)[0]
def pack(n):return struct.pack('<I',n)
def label(b):return b[8:8+u(b,4)].decode()
def strings(b):
    o=9+u(b,4)
    assert b[o-1]==1
    values=[]
    while o<len(b):
        n=u(b,o)
        values.append(b[o+4:o+4+n].decode())
        o+=4+n
    assert o==len(b)
    return values

def chunk(t,b):
    n=lib.LZ4_compressBound(len(b))
    dest=ct.create_string_buffer(n)
    c=lib.LZ4_compress_default(b,dest,len(b),n)
    assert c>0
    return struct.pack('<4sIII',t,c,len(b),0)+dest.raw[:c]

classes=('ModuleScript','Script','LocalScript')
def patch(f,out,src):
    data=list(chunks(f))
    ids={u(b):label(b) for t,b,_ in data if t==b'INST'}
    names={u(b):strings(b) for t,b,_ in data if t==b'PROP' and ids[u(b)] in classes and label(b)=='Name'}
    buf=bytearray(f.read_bytes()[:32])
    for t,b,raw in data:
        if t==b'PROP' and ids[u(b)] in classes and label(b)=='Source':
            values=[src[name] for name in names[u(b)]]
            if values!=strings(b):
                assert ids[u(b)]!='Script'
                b=b[:9+u(b,4)]+b''.join(pack(len(v))+v for v in (s.encode() for s in values))
                raw=chunk(t,b)
        buf.extend(raw)
    out.write_bytes(buf)

def xml(f,out,src):
    tree=ET.parse(f)
    changes=set()
    for a in tree.iter('Item'):
        if a.get('class') in classes:
            props={p.get('name'):p for p in a.find('Properties')}
            name=props['Name'].text
            if props['Source'].text!=src[name]:
                changes.add(name)
                props['Source'].text=src[name]
    assert changes=={'Interface','Display','Main'},changes
    tree.write(out,encoding='utf-8')
    print('PASS changed only',sorted(changes))

def verify(before,out,src):
    # Separate reference reader for verification.
    def read(b,n):
        assert len(b)==4*n
        prev=0
        a=[]
        for p,q,r,s in zip(*(b[i*n:(i+1)*n] for i in range(4))):
            v=p*16777216+q*65536+r*256+s
            prev+=v//2 if v%2==0 else -(v//2)-1
            a.append(prev)
        return a
    count=u(out.read_bytes(),20)
    by_class={}
    keys={}
    code={}
    instances={}
    for (t,b,raw),(t0,b0,raw0) in zip(chunks(out),chunks(before),strict=True):
        assert t==t0
        if t==b'INST':
            key=label(b)
            o=9+len(key)
            by_class[u(b)]=key
            instances[key]=read(b[o+4:o+4+4*u(b,o)],u(b,o))
            assert raw==raw0
        if t==b'PROP' and by_class[u(b)] in classes and label(b) in ('Name','Source'):
            if label(b)=='Name' or by_class[u(b)]=='Script':assert raw==raw0
            dest=keys if label(b)=='Name' else code
            dest.update(zip(instances[by_class[u(b)]],strings(b),strict=True))
            continue
        if t==b'PRNT':
            assert raw==raw0 and u(b,1)==count
            parent=dict(zip(read(b[5:5+4*count],count),read(b[5+4*count:],count)))
            continue
        assert raw==raw0
    assert sorted(sum(instances.values(),[]))==sorted(parent)==list(range(count))
    assert len(keys)==len(src)==len(code)
    assert all(i==-1 or i in parent for i in parent.values())
    paths={}
    for cls,root in zip(classes,['ReplicatedStorage','ServerScriptService','StarterPlayerScripts']):
        for i in instances[cls]:
            assert parent[i] in instances[root] and src[keys[i]]==code[i]
            paths[('/StarterPlayer' if cls=='LocalScript' else '')+'/'+root+'/'+keys[i]]=code[i]
    import build
    spec=build.make()
    original,_=build.parse(before.with_suffix('.rbxlx'))
    final,embedded=build.parse(out.with_suffix('.rbxlx'))
    assert original==final and embedded==paths
    expected={}
    def visit(t,path=''):
        if t.get('$className') in ('Part','SpawnLocation'):
            prop=t['$properties']
            expected[path]=prop['CFrame']+prop['Size']
        for k,v in t.items():
            if not k.startswith('$') and isinstance(v,dict):visit(v,path+'/'+k)
    visit(spec['tree'])
    assert expected.keys()==final.keys()
    for k,v in final.items():
        assert len(v)==15 and all(abs(x-y)<.0001 for x,y in zip(v,expected[k],strict=True)),k
    print('PASS RBXL + RBXLX',count,'instances,',len(paths),'script paths + full source matched;',len(final),'CFrame/size matches; untouched binary scene chunks byte-identical')

if __name__=='__main__':
    if not __debug__:raise RuntimeError('Do not disable assertions')
    f=Path(sys.argv[1]).resolve()
    root=Path(__file__).resolve().parents[1]
    for line in (root/'SHA256SUMS-v0.8.0.txt').read_text().splitlines()[:2]:
        sha,name=line.split()
        assert hashlib.sha256(f.with_suffix(Path(name).suffix).read_bytes()).hexdigest()==sha
    src={p.stem.split('.')[0]:p.read_text() for p in (root/'src').glob('*.lua')}
    out=root/'build/ToastRush-v0.8.0-p1.rbxl'
    out.parent.mkdir(exist_ok=True)
    patch(f,out,src)
    xml(f.with_suffix('.rbxlx'),out.with_suffix('.rbxlx'),src)
    verify(f,out,src)
