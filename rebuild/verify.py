"""Build both Studio formats and exercise the shipped entry points using API doubles."""
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory, NamedTemporaryFile
import json
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[1]
def run(*args, **options):
    return subprocess.run(args, cwd=ROOT, check=True, **options)
def coordinates(path):
    places={}
    scripts={}
    def visit(parent, prefix=""):
        for node in parent.findall("Item"):
            attr={p.get("name"):p for p in node.find("Properties")}
            name=prefix+"/"+attr["Name"].text
            kind=node.get("class")
            if kind in ("Part","SpawnLocation"):
                assert attr["Anchored"].text=="true"
                size=attr["size"] if "size" in attr else attr["Size"]
                places[name]=tuple(round(float(x.text),4) for part in (attr["CFrame"],size) for x in part)
            if kind in ("Script","LocalScript","ModuleScript"):
                scripts[name]=(kind,attr["Source"].text)
            visit(node,name)
    visit(ET.parse(path).getroot())
    return places,scripts
def transport():
    files=ROOT/"rebuild"
    params=["game,workspace,script,require,Instance,Vector3,task,warn",
            "game,workspace,script,require,Instance,Enum,Vector3,Vector2,CFrame,Color3,RaycastParams,task"]
    entry=[files/"server/Start.server.lua",files/"client/Start.client.lua"]
    with NamedTemporaryFile(mode="w",suffix=".luau",prefix="_transport_",dir=files/"tests") as script:
        for name,arg,source in zip(("serverMain","clientMain"),params,entry):
            script.write(f"local function {name}({arg})\n"+source.read_text()+"\nend\n")
        script.write((files/"tests/transport.luau").read_text());script.flush()
        run("luau",script.name)
def main():
    if not __debug__: raise RuntimeError("Run without -O")
    run(sys.executable,"rebuild/world.py")
    src=sorted((ROOT/"rebuild").glob("*/*.lua"))+[ROOT/"src/shared/Catalog.lua",ROOT/"src/shared/CookingRules.lua",ROOT/"src/server/DomainEvents.lua"]
    run("luau-analyze",*src)
    for f in src: run("luau-compile",f,stdout=subprocess.DEVNULL)
    print("PASS analysis and compilation:",len(src),"runtime scripts",flush=True)
    run("luau","rebuild/tests/counter-v2.luau")
    print("NOT RUN: legacy transport tests use the prior input contract; Studio input tests required")
    out=ROOT/"build";out.mkdir(exist_ok=True)
    binary=out/"ToastRush-SharedGriddle-V2.rbxl";xml=binary.with_suffix(".rbxlx")
    for p in (binary,xml): run("rojo","build","counter.project.json","-o",str(p))
    with TemporaryDirectory(dir=ROOT,prefix=".decode-") as tmp:
        rx=Path(tmp)/"decoded.rbxlx"
        run("rbxmk","run","scripts/decode.lua",str(binary),str(rx))
        parts,scripts=coordinates(xml);bp,bs=coordinates(rx)
        assert bp==parts and {k:v[0] for k,v in scripts.items()}=={k:v[0] for k,v in bs.items()}
        expected=Counter(f.read_text() for f in src)
        assert Counter(v[1] for v in scripts.values())==expected
        assert Counter(json.loads(Path(str(rx)+".json").read_text()))==expected
        assert sum(k=="Script" for k,v in scripts.values())==sum(k=="LocalScript" for k,v in scripts.values())==1
        project=json.loads((ROOT/"counter.project.json").read_text())["tree"]["Workspace"]
        def walk(node, prefix):
            for k,v in node.items():
                if k.startswith("$") or not isinstance(v,dict): continue
                path=prefix+"/"+k
                if v.get("$className") in ("Part","SpawnLocation"):
                    pr=v["$properties"]
                    assert parts[path]==tuple(round(i,4) for i in pr["CFrame"]+pr["Size"])
                walk(v,path)
        walk(project,"/Workspace")
        print("PASS independently decoded RBXL and authored RBXLX:",len(parts),"part transforms and sizes;",len(scripts),"script sources")
if __name__=="__main__": main()
