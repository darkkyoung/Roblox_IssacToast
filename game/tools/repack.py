"""Compact the hash-pinned p1 pair on Linux using Python 3.10+ and liblz4.
Run python3 tools/repack.py /path/to/ToastRush-v0.8.0-p1.rbxl with the XML next to it.
Only the pinned schema is supported. Refuse unexpected properties or layouts.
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
def refs(b,n):
    found=[]
    x=0
    for i in range(n):
        v=int.from_bytes(b[i:4*n:n],'big')
        x+=(v>>1)^-(v&1)
        found.append(x)
    return found

def encode(seq):
    raw=b''.join(struct.pack('>I',(d<<1)^(d>>31)) for d in [x-y for x,y in zip(seq,[0]+seq)])
    return b''.join(raw[i::4] for i in range(4))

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
def rows(b,n):
    data=b[9+u(b,4):]
    typ=b[8+u(b,4)]
    if typ==1:return strings(b)
    rot=[b'']*n
    if typ==16:
        j=0
        for i in range(n):
            end=j+(1 if data[j] else 37)
            rot[i]=data[j:end]
            j=end
        data=data[j:]
    width={2:1,4:4,14:12,16:12,18:4,26:3}[typ]
    assert len(data)==width*n
    return [(r,data[i::n]) for i,r in enumerate(rot)]

def inventory(f):
    data=list(chunks(f))
    ids={};members={};props={};names={};parent={}
    for t,b,_ in data:
        if t==b'INST':
            o=9+u(b,4)
            ids[u(b)]=label(b)
            members[label(b)]=refs(b[o+4:],u(b,o))
        elif t==b'PROP':
            kind=ids[u(b)]
            assert b[8+u(b,4)]!=19
            group=members[kind]
            if label(b)=='Name':names.update(zip(group,strings(b),strict=True))
            if kind=='Part' or kind in classes:
                props[kind,label(b)]=rows(b,len(group))
        elif t==b'PRNT':
            n=u(b,1)
            parent=dict(zip(refs(b[5:],n),refs(b[5+4*n:],n),strict=True))
    assert sorted(parent)==sorted(names)==sorted(sum(members.values(),[]))==list(range(u(f.read_bytes(),20)))
    def path(i):return '' if i==-1 else path(parent[i])+'/'+names[i]
    paths={i:path(i) for i in parent}
    assert len(set(paths.values()))==len(paths)
    return data,ids,members,props,paths,parent

def compact(f,out,src,drop):
    data,ids,members,props,paths,parent=inventory(f)
    keep=[i for i in sorted(parent) if paths[i] not in drop]
    index={k:i for i,k in enumerate(keep)}
    index[-1]=-1
    assert set(parent)-set(keep)<=set(members['Part']) and len(parent)-len(keep)==len(drop)
    add=len(keep)
    rs=members['ReplicatedStorage'][0]
    buf=bytearray(f.read_bytes()[:32])
    buf[20:24]=pack(add+1)
    for t,b,raw in data:
        if t==b'INST':
            o=9+u(b,4)
            keys=members[label(b)]
            new=[index[k] for k in keys if k in index]
            if label(b)=='ModuleScript':new.append(add)
            b=b[:o]+pack(len(new))+encode(new)+b[o+4+4*len(keys):]
        elif t==b'PROP' and ids[u(b)] in classes+('Part',):
            kind=ids[u(b)]
            name=label(b)
            prefix=b[:9+u(b,4)]
            values=[v for k,v in zip(members[kind],props[kind,name],strict=True) if k in index]
            if kind in classes and name in ('Name','Source'):

                keys=props[kind,'Name']+(['Scenery'] if kind=='ModuleScript' else [])
                values=keys if name=='Name' else [src[x] for x in keys]
            if prefix[-1]==1:
                b=prefix+b''.join(pack(len(v))+v for v in (s.encode() for s in values))
            else:
                a,c=zip(*values)
                b=prefix+b''.join(a)+b''.join(bytes(v) for v in zip(*c,strict=True))
        elif t==b'PRNT':
            keys=[i for i in parent if i in index]
            a=[index[i] for i in keys];c=[index[parent[i]] for i in keys]
            j=keys.index(rs)
            a.insert(j,add);c.insert(j,index[rs])
            b=b'\0'+pack(add+1)+encode(a)+encode(c)
        else:
            buf.extend(raw)
            continue
        buf.extend(chunk(t,b))
    out.write_bytes(buf)
    _,_,m2,p2,path2,par2=inventory(out)
    assert {path2[k] for k in par2}=={paths[k] for k in keep}|{'/ReplicatedStorage/Scenery'}
    for k,v in props.items():
        kind,name=k
        if kind=='Part':
            assert p2[k]==[row for i,row in zip(members[kind],v,strict=True) if i in index],k
    code={path2[i]:s for kind in classes for i,s in zip(m2[kind],p2[kind,'Source'],strict=True)}
    assert len(code)==len(src) and all(src[k.split('/')[-1]]==s for k,s in code.items())
    print('PASS RBXL',len(par2),'instances, complete parent paths, all retained Part properties bit exact')
    return code

def xml(f,out,src,drop):
    import copy
    tree=ET.parse(f)
    def visit(a,path):
        for item in a.findall('Item'):
            g=item.find('Properties')
            key=g.find('*[@name="Name"]').text
            p=path+'/'+key
            if p in drop:
                assert item.get('class')=='Part' and not item.findall('Item')
                a.remove(item)
            elif item.get('class') in classes:
                g.find('*[@name="Source"]').text=src[key]
                if key=='Griddles':
                    b=copy.deepcopy(item)
                    b.set('referent','RBX000000000000000000000000000000FA')
                    b.find('Properties/*[@name="Name"]').text='Scenery'
                    b.find('Properties/*[@name="Source"]').text=src['Scenery']
                    a.append(b)
            else:visit(item,p)
    visit(tree.getroot(),'')
    rr=[p.get('referent') for p in tree.iter('Item')]
    assert len(set(rr))==len(rr)
    tree.write(out,encoding='utf-8')

if __name__=='__main__':
    if not __debug__:raise RuntimeError('Do not disable assertions')
    f=Path(sys.argv[1]).resolve()
    root=Path(__file__).resolve().parents[1]
    for line in (root/'SHA256SUMS-v0.8.0-p1.txt').read_text().splitlines()[:2]:
        sha,name=line.split()
        assert hashlib.sha256(f.with_suffix(Path(name).suffix).read_bytes()).hexdigest()==sha
    src={p.stem.split('.')[0]:p.read_text() for p in (root/'src').glob('*.lua')}
    out=root/'build/ToastRush-v0.8.0-p2.rbxl'
    out.parent.mkdir(exist_ok=True)
    import build
    spec=build.make()
    expected={}
    def visit(t,path=''):
        if t.get('$className') in ('Part','SpawnLocation'):
            prop=t['$properties']
            expected[path]=prop['CFrame']+prop['Size']
        for k,v in t.items():
            if not k.startswith('$') and isinstance(v,dict):visit(v,path+'/'+k)
    visit(spec['tree'])
    original,_=build.parse(f.with_suffix('.rbxlx'))
    drop=set(original)-set(expected)
    assert len(drop)==5471 and all(p.startswith('/ServerStorage/Venues/') for p in drop)
    code=compact(f,out,src,drop)
    xml(f.with_suffix('.rbxlx'),out.with_suffix('.rbxlx'),src,drop)
    final,embedded=build.parse(out.with_suffix('.rbxlx'))
    assert code==embedded and set(expected)==set(final)
    for k,v in final.items():
        assert original[k]==v and len(v)==15 and all(abs(x-y)<.0001 for x,y in zip(v,expected[k],strict=True)),k
    print('PASS RBXL + RBXLX',len(code),'scripts and paths,',len(final),'static CFrame/size matches')
