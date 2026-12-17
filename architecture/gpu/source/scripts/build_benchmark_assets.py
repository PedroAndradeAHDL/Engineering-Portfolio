#!/usr/bin/env python3
"""Build GPUA from exact validated benchmark OBJ, keeping original BIN immutable."""
from pathlib import Path
import hashlib,json,struct,zipfile,math
R=Path(__file__).resolve().parents[1]
A=R/'assets'; D=R/'verification/data'
ORIG=A/'GPU_ASSETS_FLASH_0x100000.bin'; TEST=A/'GPU_BENCHMARK_FLASH_0x400000.bin'; BOTH=A/'GPU_DUAL_ASSETS_FLASH_0x100000.bin'
sha=lambda b:hashlib.sha256(b).hexdigest()
ORIG_SHA='5a17aa242facc82357b4594dbe8536d46b0f5d6c445ea568d8a18a73b446386b'
def quant(x,scale,lo,hi):
 v=round(float(x)*scale);assert lo<=v<=hi,(x,v);return v

def faces_from_obj(raw):
 vs=[]; uv=[]; ns=[]
 for line in raw.decode('ascii').splitlines():
  a=line.split()
  if not a:continue
  if a[0]=='v':vs.append([quant(x,512,-2048,2047) for x in a[1:]])
  elif a[0]=='vt':uv.append([quant(a[1],128,0,127),quant(1-float(a[2]),128,0,127)])
  elif a[0]=='vn':ns.append([quant(x,1024,-2048,2047) for x in a[1:]])
  elif a[0]=='f':
   assert len(a)==4
   idx=[tuple(int(x)-1 for x in t.split('/')) for t in a[1:]]
   assert len({n for _,_,n in idx})==1
   xyz=[c for i,_,_ in idx for c in vs[i]]; tex=[c for _,i,_ in idx for c in uv[i]]; normal=ns[idx[0][2]]
   assert len(xyz)==9 and len(tex)==6 and len(normal)==3
   assert 1022<=math.sqrt(sum(x*x for x in normal))<=1026
   p=0x10000 # static metadata, full intensity if override is ever selected
   for field,bits in [(xyz,12),(tex,8),(normal,12)]:
    for x in field:p=(p<<bits)|(x&((1<<bits)-1))
   yield p

def build():
 original=ORIG.read_bytes(); assert sha(original)==ORIG_SHA
 with zipfile.ZipFile(R/'benchmark/GPU_Benchmark_Mode_V1_Python.zip') as z:
  mn=next(n for n in z.namelist() if n.endswith('/manifesto_benchmark.json')); root=mn.rsplit('/',1)[0]+'/'
  m=json.loads(z.read(mn)); texture=z.read(root+m['texture']); assert len(texture)==16384 and sha(texture)==m['texture_sha256']
  w=[0x41555047,0,0,10]; count=0; offset=44; tex_off=742044
  for i,model in enumerate(m['models']):
   assert model['id']==i and model['geom_offset']==offset and model['tex_offset']==tex_off
   w += [offset,model['faces'],tex_off,0];offset+=7*model['faces']
  assert offset==tex_off
  for model in m['models']:
   raw=z.read(root+model['obj']);assert sha(raw)==model['obj_sha256']
   f=list(faces_from_obj(raw));assert len(f)==model['faces'];count+=len(f)
   for p in f:w.extend((p>>(32*i))&0xffffffff for i in range(7))
  w+=list(struct.unpack('<4096I',texture));assert count==106000 and len(w)==746140
  w[1]=len(w);w[2]=sum(w[4:])&0xffffffff
  bench=struct.pack('<%dI'%len(w),*w)
  both=original+b'\xff'*(0x300000-len(original))+bench
  assert both[:len(original)]==original and both[0x300000:]==bench and 0x100000+len(both)<=0x800000
  manifest=dict(m,format='GPUA',revision='V517',status='CANDIDATE_OFFLINE',words32=len(w),bytes=len(bench),sum32=f'{w[2]:08X}',sha256=sha(bench),flash_address_x16=f'{0x200000:08X}',flash_length_x16=f'{len(bench)//2:08X}',combined_sha256=sha(both),combined_bytes=len(both),combined_flash_address_x16='00080000',combined_flash_length_x16=f'{len(both)//2:08X}',original_sha256=sha(original))
  return bench,both,manifest,w

def main():
 import sys
 bench,both,m,w=build()
 if '--write' in sys.argv:
  TEST.write_bytes(bench);BOTH.write_bytes(both)
  (A/'manifesto_benchmark.json').write_text(json.dumps(m,indent=2)+'\n')
  (D/'GPU_BENCHMARK_SSRAM_WORDS.hex').write_text(''.join(f'{x:08X}\n' for x in w),encoding='ascii')
 else:
  assert TEST.read_bytes()==bench and BOTH.read_bytes()==both
  assert json.loads((A/'manifesto_benchmark.json').read_text())==m
  assert (D/'GPU_BENCHMARK_SSRAM_WORDS.hex').read_text(encoding='ascii')==''.join(f'{x:08X}\n' for x in w)
 print('PASS_BENCHMARK_BIN',len(w),'words',len(bench),'bytes',m['sha256'],'combined',len(both),m['combined_sha256'])
if __name__=='__main__':main()
