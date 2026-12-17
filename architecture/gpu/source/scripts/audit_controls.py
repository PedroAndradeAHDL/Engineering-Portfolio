"""Audit assets and safe camera radius for both supported axes; no RTL simulation."""
from pathlib import Path
import runpy, hashlib, json, numpy as np
ROOT=Path(__file__).resolve().parents[1]
x=runpy.run_path(str(ROOT/'scripts/audit_assets.py'))
expected='5a17aa242facc82357b4594dbe8536d46b0f5d6c445ea568d8a18a73b446386b'
assert hashlib.sha256((ROOT/'assets/GPU_ASSETS_FLASH_0x100000.bin').read_bytes()).hexdigest()==expected
qsf=(ROOT/'_GPU.qsf').read_text()
for signal,pin in {'SW17':'H25','SW[0]':'V28','SW[1]':'U30','KEY[0]':'AA26','KEY[1]':'AE25','KEY[2]':'AF30','KEY[3]':'AE26'}.items():
 assert f'set_location_assignment PIN_{pin} -to {signal}' in qsf
 assert f'set_instance_assignment -name IO_STANDARD "2.5 V" -to {signal}' in qsf
maxr={i:0. for i in (21,22,23)}
for (mid,g),ids in x['by_group'].items():
 if mid not in maxr:continue
 xyz=np.stack([x['decode'](x['words_by_model'][mid][i])[0] for i in ids])
 def upd(q):
  maxr[mid]=max(maxr[mid],float(np.sqrt(np.maximum(q[...,0]**2+q[...,2]**2,q[...,1]**2+q[...,2]**2)).max())/512)
 if g==0:upd(xyz);continue
 t=x['tracks'][mid,g];stride=4 if t['kind']=='hand' else t['stride'];period=1024 if t['kind']=='hand' else t['period']
 for k in range(period):
  p=x['join'](x['w'][t['base']+k*stride:t['base']+(k+1)*stride]);quad=t['kind']=='quad'
  if not (p>>(61 if quad else 117))&1:continue
  if quad:
   center=np.array([x['sign'](p&4095,12),x['sign']((p>>12)&4095,12)]);M=np.array([x['sign']((p>>sh)&255,8) for sh in (24,32,40,48)]).reshape(2,2);xy=np.where(xyz[:,:,:2]<0,-1,1)@M.T+center;q=np.concatenate((xy,np.full((*xy.shape[:-1],1),[-128,-138,-143,-143][p>>62])),axis=-1)
  else:
   M=np.array([x['sign']((p>>(9*i))&511,9) for i in range(9)]).reshape(3,3);tr=np.array([x['sign']((p>>(81+12*i))&4095,12) for i in range(3)]);q=(xyz@M.T+64)//128+tr
  upd(q)
# Conservative rounding margin plus near plane Z=1/16.
min_z={21:3.75,22:3.75,23:4.5}
assert all(maxr[i]+0.08<min_z[i] for i in maxr),maxr
report={'status':'PASS_OFFLINE','bin_sha256':expected,'pin_assignments':'PASS','rotation_radius_by_model':maxr,'mechanical_min_z':min_z,'min_depth_conservative':{i:min_z[i]-maxr[i]-0.01 for i in maxr},'rtl_simulation':'PENDING','timing':'PENDING'}
(ROOT/'RESULTADOS/controls_audit.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2));print('PASS_CONTROLS_OFFLINE')
