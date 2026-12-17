"""Auditoria independente do GPUA final e modelo inteiro das operacoes RTL.
Nao substitui ModelSim, sintese ou teste fisico. Confere os vetores para o TB.
"""
from pathlib import Path
import struct,json,hashlib,random,sys
import numpy as np
R=Path(__file__).resolve().parents[1];A=R/'assets';D=R/'verification/data';m=json.loads((A/'manifesto_assets.json').read_text(encoding='utf8'));raw=(A/'GPU_ASSETS_FLASH_0x100000.bin').read_bytes();w=np.frombuffer(raw,dtype='<u4')
assert hashlib.sha256(raw).hexdigest()==m['sha256']=='5a17aa242facc82357b4594dbe8536d46b0f5d6c445ea568d8a18a73b446386b'
assert int(w[0])==0x41555047 and int(w[1])==len(w)==m['words32'] and int(w[3])==25 and 104<=len(w)<=786431
assert int(w[2])==int(w[4:].sum(dtype=np.uint64))&0xffffffff
assert (D/'GPU_ASSETS_SSRAM_WORDS.hex').read_bytes().splitlines()==[f'{x:08X}'.encode() for x in w]
tracks={(t['model'],t['group']):t for t in m['animation_tracks']}
assert len(tracks)==len(m['animation_tracks'])
case_lines=(D/'animation_track_cases.vh').read_text().splitlines();rtl=(R/'rtl/assets/animation/Animation_Track_Address.v').read_text();assert all(line in rtl for line in case_lines)
def sign(x,n):return (x^(1<<(n-1)))-(1<<(n-1))
def join(x):return sum(int(v)<<(32*i) for i,v in enumerate(x))
def pack12(v):return int(v)&4095
def decode(word):
 p=np.array([sign((word>>(180-12*i))&4095,12) for i in range(9)],dtype=np.int64).reshape(3,3)
 n=np.array([sign((word>>sh)&4095,12) for sh in (24,12,0)],dtype=np.int64);return p,n

def record(t,k):
 if t['kind']=='hand':
  rem=k%10;bt=k if rem==0 else k+3 if rem==1 else k-rem+10
  phase=((t['initial']-t['step']*bt)&0xffffffff)>>22;stride=4
 else:
  phase=(k//2 if t['kind'] in ('quad','half') else k)%t['period'];stride=t['stride']
 off=t['base']+phase*stride;return join(w[off:off+stride]),t['kind']=='quad'
def transform(word,pose,quad):
 p,n=decode(word);old=word
 if quad:
  active=(pose>>61)&1;col=(pose>>56)&31
  if active:
   center=np.array([sign(pose&4095,12),sign((pose>>12)&4095,12)])
   coeff=np.array([sign((pose>>sh)&255,8) for sh in (24,32,40,48)]).reshape(2,2)
   xy=np.where(p[:,:2]<0,-1,1)@coeff.T+center;p=np.column_stack([xy,np.full(3,[-128,-138,-143,-143][pose>>62])]);n=np.array([0,0,-1024])
  else:p=np.zeros((3,3),dtype=np.int64)
  override=active
 else:
  active=(pose>>117)&1;override=(pose>>118)&1;col=(pose>>119)&31
  if active:
   M=np.array([sign((pose>>(9*i))&511,9) for i in range(9)]).reshape(3,3);tr=np.array([sign((pose>>(81+12*i))&4095,12) for i in range(3)])
   p=(p@M.T+64)//128+tr;n=(n@M.T+64)//128
  else:p=np.zeros((3,3),dtype=np.int64);override=0
 assert p.min()>=-2048 and p.max()<=2047 and n.min()>=-2048 and n.max()<=2047
 word=(old & ~(((1<<108)-1)<<84));word|=sum(pack12(v)<<(180-12*i) for i,v in enumerate(p.flat))
 if active:
  word=(word&~((1<<36)-1))|sum(pack12(v)<<(24-12*i) for i,v in enumerate(n))
 if override:
  u=(col%8)*16+8;v=(col//8)*16+8;uv=(u<<8)|v;word=(word&~(((1<<48)-1)<<36))|((uv<<32|uv<<16|uv)<<36)
 return word
# Complete asset range and frozen-image identity.
used=[];geo_faces=0;by_group={};words_by_model={};vec=[];rng=random.Random(580)
for i in range(25):
 off,c,tx,flag=map(int,w[4+4*i:8+4*i]);assert 0<c<=9024;assert 104<=off and off+c*7<=len(w);assert 104<=tx and tx+4096<=len(w);geo_faces+=c
 used.append((off,off+c*7,'geom'+str(i)));used.append((tx,tx+4096,'texture'))
 if i<21 and i not in (0,2,20):continue
 faces=[join(w[off+j*7:off+(j+1)*7]) for j in range(c)];words_by_model[i]=faces
 groups={}
 for j,word in enumerate(faces):groups.setdefault(word>>214 if i>=21 else 0,[]).append(j)
 for g,idx in groups.items():
  if i>=21 and g:assert (i,g) in tracks
  by_group[i,g]=idx
  for tick in ([0,1,23,71999] if i==21 else [0,1,19,39] if i==22 else [0,55,137,199] if i==23 else [0,37,93,159] if i==24 else [0]):
   pose,quad=record(tracks[i,g],tick) if i>=21 and g else (0,False)
   for j in idx[:2]:
    original=faces[j];expected=transform(original,pose,quad) if i>=21 and g else original
    vec.append((i,tick,j,c,off,original,pose,int(quad),expected))
assert geo_faces==m['total_geometry_faces']
# Validate every stored sample on every face belonging to its group, vectorized.
nsamples=0;nvertices=0;max_abs=0;min_coord=0;max_coord=0
for (mid,g),t in tracks.items():
 ids=by_group[mid,g];faces=words_by_model[mid];xyz=np.stack([decode(faces[i])[0] for i in ids]);norm=np.stack([decode(faces[i])[1] for i in ids]);
 if t['kind']=='hand':period=1024;stride=4
 else:period=t['period'];stride=t['stride']
 off=t['base'];assert off>=104 and off+period*stride<=len(w);used.append((off,off+period*stride,'pose'))
 for k in range(period):
  p=join(w[off+k*stride:off+(k+1)*stride]);quad=t['kind']=='quad';active=(p>>(61 if quad else 117))&1
  nsamples+=1
  if not active:continue
  if quad:
   center=np.array([sign(p&4095,12),sign((p>>12)&4095,12)]);M=np.array([sign((p>>sh)&255,8) for sh in (24,32,40,48)]).reshape(2,2);q=np.where(xyz[:,:,:2]<0,-1,1)@M.T+center
  else:
   M=np.array([sign((p>>(9*i))&511,9) for i in range(9)]).reshape(3,3);tr=np.array([sign((p>>(81+12*i))&4095,12) for i in range(3)]);q=(xyz@M.T+64)//128+tr;nn=(norm@M.T+64)//128;assert nn.min()>=-2048 and nn.max()<=2047
  assert q.min()>=-2048 and q.max()<=2047,(mid,g,k,q.min(),q.max());min_coord=min(min_coord,int(q.min()));max_coord=max(max_coord,int(q.max()));nvertices+=len(xyz)*3
# Identical texture/hand ranges may share storage; nothing else overlaps.
last=104
for a,b,label in sorted(set(used)):
 assert a==last,(a,b,label,last);last=b
assert last==len(w)
# test fixtures packed little-endian fields, independent expectations for actual SRAM + adapter.
# record fields widths: model 5,tick17,index14,count14,base20,raw224,pose128,quad1,expected224=647
out=[]
for vals in vec:
 packed=0;shift=0
 for v,n in zip(vals,(5,17,14,14,20,224,128,1,224)):
  assert int(v)<1<<n;packed|=int(v)<<shift;shift+=n
 out.append(f'{packed:0162X}\n')
assert (D/'animation_vectors.hex').read_text(encoding='ascii')==''.join(out), 'Vetores de animacao divergentes'
report={'status':'PASS_OFFLINE','models':25,'faces':geo_faces,'words':len(w),'free_words':786432-len(w),'tracks':len(tracks),'pose_records_checked':nsamples,'active_vertex_instances_checked':nvertices,'q3_9_min':min_coord,'q3_9_max':max_coord,'rtl_vectors':len(vec),'frozen_image':'SHA256_IDENTICAL','rtl_simulation':'PENDING','timing':'PENDING','sha256':m['sha256']}
(R/'RESULTADOS').mkdir(exist_ok=True);(R/'RESULTADOS/assets_audit.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2));print('PASS_ASSETS_AUDIT')
