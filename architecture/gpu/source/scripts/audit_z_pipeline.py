#!/usr/bin/env python3
"""Independent arithmetic and queue model; not HDL simulation or STA."""
import random,json
from pathlib import Path
from collections import deque
rng=random.Random(515)
num=400<<32; skip=19; bits=48-skip
prefix=num>>bits
assert prefix==3200 and prefix<4097
n=0
for d in list(range(4097,4097+16384))+[65536,8192,0x7fffffff,400<<16]+[rng.randrange(4097,1<<31) for _ in range(50000)]:
    q=0;r=prefix
    for bit in reversed(range(bits)):
        r=(r<<1)|((num>>bit)&1)
        ge=r>=d
        if ge:r-=d
        q=(q<<1)|ge
    assert (q,r)==divmod(num,d)
    assert q+(2*r>d or (2*r==d and q&1)) < (1<<31)
    n+=1
# Model the extra slot, synchronous held BRAM response, ordered retirement,
# arbitrary read and output stalls, empty groups, resets, and triangle drain.
# Memory oracle computes the depth result independently at retirement.
slots=[None,None,None]; pending=deque(); memory={}; reference={}; ident=0
retired=0;reset_count=0;read_stalls=0;out_stalls=0;simultaneous=0;peak=0
for t in range(200000):
    if t%997==0:
        slots=[None,None,None];pending.clear();memory.clear();reference.clear();reset_count+=1
    s0,s1,s2=slots
    ready=rng.randrange(4)!=0; zready=rng.randrange(5)!=0
    advance=s2 is None or ready
    read_fire=s0 is not None and advance and zready
    accept=s0 is None or read_fire
    if s0 is not None and advance and not zready:read_stalls+=1
    if not advance:out_stalls+=1
    # Unique group addresses during a triangle. Revisit only after drain.
    if s2 is not None and ready:
        addr,z,uv,mask,passed=s2
        assert pending.popleft()==(addr,z,uv,mask)
        old=reference.get(addr,[511]*16)
        expected=tuple(bool(mask>>j&1 and z[j]<old[j]) for j in range(16))
        assert passed==expected
        reference[addr]=[z[j] if expected[j] else old[j] for j in range(16)]
        memory[addr]=[z[j] if passed[j] else memory.get(addr,[511]*16)[j] for j in range(16)]
        assert reference[addr]==memory[addr]
        retired+=1
    if advance:
        if s1 is None:slots[2]=None
        else:
            addr,z,uv,mask,prev=s1
            slots[2]=(addr,z,uv,mask,tuple(bool(mask>>j&1 and z[j]<prev[j]) for j in range(16)))
        slots[1]=None
        if read_fire:
            addr,z,uv,mask=s0
            if s2 is not None and ready:assert addr!=s2[0]
            slots[1]=(addr,z,uv,mask,tuple(memory.get(addr,[511]*16)))
    if accept:
        slots[0]=None
        if (ident%64!=0 or not any(slots)) and rng.randrange(4)!=0:
            item=(ident%64,tuple(rng.randrange(511) for _ in range(16)),rng.getrandbits(1024),rng.randrange(1,65536))
            ident+=1;pending.append(item);slots[0]=item
            simultaneous+=int(read_fire)
    assert len(pending)==sum(x is not None for x in slots)
    peak=max(peak,len(pending))
assert peak==3 and simultaneous and read_stalls and out_stalls
out=dict(status='PASS_SOFTWARE_MODEL',divisions=n,prefix=prefix,queue_cycles=200000,retired=retired,resets=reset_count,read_stalls=read_stalls,output_stalls=out_stalls,simultaneous=simultaneous,peak_slots=peak,rtl='PENDING',quartus='PENDING')
p=Path(__file__).resolve().parents[1]/'RESULTADOS';p.mkdir(exist_ok=True);(p/'z_pipeline_offline.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out,indent=2))
