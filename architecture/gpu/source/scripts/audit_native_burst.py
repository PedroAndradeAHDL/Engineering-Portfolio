#!/usr/bin/env python3
"""Byte-level equivalence and physical beat order model, NOT RTL simulation."""
from pathlib import Path
import random,json
from audit_lane16 import pack
R=Path(__file__).resolve().parents[1]
rng=random.Random(514)
counts={0:0,1:0,2:0,3:0,4:0};old_cycles=new_cycles=0; checks=0
for mask in range(65536):
    for base in (0,119996,5):
        d=rng.getrandbits(128); p=pack(1,base,d,mask)
        old=[rng.getrandbits(32) for _ in range(4)]
        oracle=old.copy(); actual=old.copy()
        for j in range(16):
            if mask>>j&1:
                w,b=divmod(j,4);oracle[w]=(oracle[w]&~(255<<(8*b)))|(((d>>(8*j))&255)<<(8*b))
        slots=[(p>>(1 if i==0 else 56+36*(i-1)))&((1<<36)-1) for i in range(4)]
        present=sum(bool(s&15) for s in slots)
        native=base%4==0 and base<=119996 and present>=2
        if native:
            for order in (0,1):
                actual=old.copy(); extra=p>>56; payload=slots[0]
                for beat in range(4):
                    # Aligned base makes linear and interleaved sequences equal.
                    offset=(base%4)^beat if order else (base+beat)%4
                    m=payload&15; w=payload>>4
                    for b in range(4):
                        if m>>b&1:actual[offset]=(actual[offset]&~(255<<(8*b)))|(w&(255<<(8*b)))
                    payload=extra&((1<<36)-1);extra>>=36
                assert actual==oracle
        else:
            for i,payload in enumerate(slots):
                for b in range(4):
                    if payload>>b&1:actual[i]=(actual[i]&~(255<<(8*b)))|((payload>>4)&(255<<(8*b)))
            assert actual==oracle
        checks+=1
        if base==0:
            counts[present]+=1;old_cycles+=4*present;new_cycles+=6 if native else 4*present
out=dict(status='PASS_SOFTWARE_MODEL',masks=65536,group_cases=checks,aligned_group_distribution=counts,old_cycles=old_cycles,new_cycles=new_cycles,rtl='PENDING',quartus='PENDING')
(R/'RESULTADOS').mkdir(exist_ok=True);(R/'RESULTADOS/native_burst_offline.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out,indent=2))
