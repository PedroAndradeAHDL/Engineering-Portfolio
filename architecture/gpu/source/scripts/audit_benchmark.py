#!/usr/bin/env python3
"""Focused offline audit. Not HDL simulation, STA, or hardware validation."""
from pathlib import Path
import hashlib,struct,json,zipfile
import numpy as np
from build_benchmark_assets import build,ORIG,TEST,BOTH,ORIG_SHA
R=Path(__file__).resolve().parents[1]; A=R/'assets';D=R/'verification/data'; L=R/'RESULTADOS'
sha=lambda b:hashlib.sha256(b).hexdigest()

def signed(q,b):return (q^(1<<(b-1)))-(1<<(b-1))
def audit():
 bench,combined,m,expected=build();raw=TEST.read_bytes();old=ORIG.read_bytes()
 assert raw==bench and BOTH.read_bytes()==combined
 assert json.loads((A/'manifesto_benchmark.json').read_text())==m
 w=np.frombuffer(raw,dtype='<u4');o=np.frombuffer(old,dtype='<u4')
 for a,n,fixture in [(o,25,'GPU_ASSETS_SSRAM_WORDS.hex'),(w,10,'GPU_BENCHMARK_SSRAM_WORDS.hex')]:
  assert a[0]==0x41555047 and a[1]==len(a) and a[3]==n and int(a[2])==int(a[4:].sum(dtype=np.uint64))&0xffffffff
  assert (D/fixture).read_bytes().splitlines()==[f'{v:08X}'.encode() for v in a]
  assert 4+4*n<=len(a)<=786431
  physical=np.arange(len(a),dtype=np.int64);physical+=np.where(physical<393216,0x20000,0x40000)
  assert len(np.unique(physical))==len(a) and ((physical>=0x20000)&(physical<0x80000)|(physical>=0xA0000)&(physical<0x100000)).all()
 assert sha(old)==ORIG_SHA
 assert combined[:len(old)]==old and combined[len(old):0x300000]==b'\xff'*(0x300000-len(old)) and combined[0x300000:]==raw
 assert 0x100000+len(combined)<=0x800000
 orig=json.loads((R/'docs/baseline_rtl_sha256.json').read_text());changed={p for p,h in orig.items() if sha((R/p).read_bytes())!=h}
 assert changed=={'rtl/platform/DE2i150_GPU_Top.v','rtl/assets/boot/Asset_Bootloader.v','rtl/assets/boot/Asset_System.v','rtl/assets/boot/Model_Catalog.v','rtl/assets/boot/Model_DMA.v','rtl/scene/Scene_Render_System.v','rtl/scene/Scene_Controller.v'}
 assert len(orig)==65
 new={p.relative_to(R).as_posix() for p in (R/'rtl').rglob('*.v')}-set(orig)
 assert new=={'rtl/platform/input/Boot_Mode_Select.v'}
 # Independently decode packed faces; evaluate the quantized reference pose.
 results=[];off=44;all_count=0
 for model in m['models']:
  i=model['id'];base,count,tex,flag=map(int,w[4+4*i:8+4*i]);assert base==off and tex==742044 and flag==0 and 0<count<=15000
  q=w[base:base+count*7].reshape(-1,7)
  fields=[sum(int(x)<<(32*j) for j,x in enumerate(row)) for row in q]
  assert all(f>>192==0x10000 for f in fields)
  xyz=np.array([[signed((f>>(180-12*j))&4095,12) for j in range(9)] for f in fields],np.int64).reshape(-1,3,3)
  uv=np.array([[(f>>(76-8*j))&255 for j in range(6)] for f in fields],np.int64).reshape(-1,3,2)
  normal=np.array([[signed((f>>s)&4095,12) for s in (24,12,0)] for f in fields],np.int64)
  assert (uv<=127).all() and (np.abs(np.linalg.norm(normal,axis=1)-1024)<2).all()
  cr=np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]);assert (np.linalg.norm(cr,axis=1)>0).all() and (np.sum(cr*normal,axis=1)>0).all()
  # OBJ uses vt upward; GPU texture memory is top-down. Check independently against text.
  with zipfile.ZipFile(R/'benchmark/GPU_Benchmark_Mode_V1_Python.zip') as z:
   n=next(n for n in z.namelist() if n.endswith('/'+model['obj']));obj=z.read(n).decode('ascii').splitlines()
   v=np.array([[float(x) for x in s.split()[1:]] for s in obj if s.startswith('v ')])
   t=np.array([[float(x) for x in s.split()[1:]] for s in obj if s.startswith('vt ')])
   no=np.array([[float(x) for x in s.split()[1:]] for s in obj if s.startswith('vn ')])
   assert np.array_equal(np.rint(v*512).astype(np.int64).reshape(-1,3,3),xyz)
   t[:,1]=1-t[:,1];assert np.array_equal(np.rint(t*128).astype(np.int64).reshape(-1,3,2),uv)
   assert np.array_equal(np.rint(no*1024).astype(np.int64),normal)
  zq=xyz[:,:,2]*128+262144;assert zq.min()>4096
  # Nearest-even Q16.16 projection (same mathematical operations as vertex projector at theta=0).
  fac=np.rint(400*65536.0*65536/zq).astype(np.int64)
  X=400*65536+np.rint(xyz[:,:,0]*128*fac/65536.0).astype(np.int64)
  Y=300*65536-np.rint(xyz[:,:,1]*128*fac/65536.0).astype(np.int64)
  assert X.min()>=0 and X.max()<=799*65536 and Y.min()>=0 and Y.max()<=599*65536
  # Normalized edge equations and exact integer sample inclusion, batched.
  aa=Y-np.roll(Y,-1,axis=1);bb=np.roll(X,-1,axis=1)-X;cc=-(aa*X+bb*Y);area=cc.sum(axis=1)
  assert (area!=0).all();sg=np.where(area>0,-1,1)[:,None];aa*=sg;bb*=sg;cc*=sg
  tl=(aa<0)|((aa==0)&(bb<0));loX=(X.min(axis=1)+65535)//65536;hiX=X.max(axis=1)//65536;loY=(Y.min(axis=1)+65535)//65536;hiY=Y.max(axis=1)//65536
  fragments=0;min_frag=10**9
  for start in range(0,count,64):
   sl=slice(start,min(count,start+64));xx=(loX[sl,None,None]+np.arange(int((hiX-loX+1)[sl].max()))[None,None,:]);yy=(loY[sl,None,None]+np.arange(int((hiY-loY+1)[sl].max()))[None,:,None]);ok=(xx<=hiX[sl,None,None])&(yy<=hiY[sl,None,None]);xx=xx*65536;yy=yy*65536
   for e in range(3):
    ed=aa[sl,e,None,None]*xx+bb[sl,e,None,None]*yy+cc[sl,e,None,None];ok&=(ed<0)|((ed==0)&tl[sl,e,None,None])
   cs=ok.sum(axis=(1,2));assert cs.min()>0;fragments+=int(cs.sum());min_frag=min(min_frag,int(cs.min()))
  assert fragments==model['fragmentos_cobertos'],(model['name'],fragments,model['fragmentos_cobertos'])
  results.append(dict(id=i,name=model['name'],faces=count,fragments=fragments,min_fragments=min_frag));off+=7*count;all_count+=count
 assert off==742044 and all_count==106000 and off+4096==len(w)
 # Check real, not neutralized, ID goes to stream / DMA. Presentation-only consumers see neutral ID.
 render=(R/'rtl/scene/Scene_Render_System.v').read_text();assert '.selected_model(model_select_active)' in render and 'effect_model = use_benchmark ? 5\'d0 : model_select_active' in render
 assert render.count('.model_id(effect_model)')==3 and render.count('.model_select(effect_model)')==2
 top=(R/'rtl/platform/DE2i150_GPU_Top.v').read_text();assert '.sw16_async(SW16)' in top and '.profile_enable_async(SW17)' in top
 report=dict(status='PASS_OFFLINE',original_sha256=sha(old),benchmark_sha256=sha(raw),combined_sha256=sha(combined),words=len(w),faces=all_count,free_words=786432-len(w),rtl_unchanged=58,rtl_modified=sorted(changed),rtl_added=sorted(new),projection='Q16.16 reference approximation; not bit-exact RTL simulation',models=results,modelsim='PENDING',quartus='PENDING',hardware='PENDING')
 L.mkdir(exist_ok=True);(L/'benchmark_audit.json').write_text(json.dumps(report,indent=2)+'\n')
 print(json.dumps(report,indent=2));print('PASS_BENCHMARK_OFFLINE')
if __name__=='__main__':audit()
