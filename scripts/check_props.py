from pathlib import Path
import os,shutil,subprocess,tempfile,sys
from test_sandbox import ROOT,main
if __name__=='__main__':
 main()
 with tempfile.TemporaryDirectory() as td:
  tmp=Path(td)
  for n in ['src','config','scripts','tests','.luaurc','default.project.json']:
   f=ROOT/n
   if f.is_dir():shutil.copytree(f,tmp/n)
   else:shutil.copyfile(f,tmp/n)
  with (tmp/'tests/phase1f.luau').open('a') as f:
   f.write('\nlocal function sandboxClient(game,workspace,script,Enum,UDim2,require,warn)\n')
   f.write((ROOT/'sandbox/client/Start.client.lua').read_text()+'\nend\n'+(ROOT/'tests/props_view.luau').read_text())
  print('Rebuilding and executing classic regression in a temporary checkout (historical builds untouched).',flush=True)
  subprocess.run([sys.executable,'scripts/check.py'],cwd=tmp,check=True)
