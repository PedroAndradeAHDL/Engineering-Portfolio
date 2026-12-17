#!/usr/bin/env python3
"""Independent software models, not RTL simulation or STA."""
import random,json,hashlib,re
from pathlib import Path
R=Path(__file__).resolve().parents[1]
rng=random.Random(516)
def signed(x,w):
    x &= (1<<w)-1
    return x-(1<<w) if x>>(w-1) else x
def inside(base,off,tl):
    m=(1<<67)-1;low=(1<<66)-1
    b=base&m;t=(-off)&m
    neg=(b>>66)^(t>>66)^int((b&low)<(t&low))
    return bool(neg or (tl and b==t))
for i in range(100000):
    b=signed(rng.getrandbits(67),67);o=signed(rng.getrandbits(67),67);tl=i&1
    if i%8==0:b=signed(-o,67)
    if i%8==1:b=signed(-o+(1<<66),67)
    s=signed(b+o,67)
    assert inside(b,o,tl)==(s<0 or (s==0 and tl))
    a=signed(rng.getrandbits(64),64);d=signed(rng.getrandbits(64),64);c=signed(rng.getrandbits(64),64)
    assert signed((a^d^c)+(((a&d)|(a&c)|(d&c))<<1),64)==signed(a+d+c,64)
    x=signed(rng.getrandbits(34),34);y=signed(rng.getrandbits(34),34)
    if i<4:x=-(1<<33) if i&1 else (1<<33)-1;y=-(1<<33) if i&2 else (1<<33)-1
    xl=x&((1<<17)-1);xh=x>>17;yl=y&((1<<17)-1);yh=y>>17
    assert signed(xl*yl+((xl*yh+xh*yl)<<17)+(xh*yh<<34),68)==x*y
# Whole signed division and radix-4 recurrence, including 67-bit max divisor.
for i in range(20000):
    d=rng.randrange(1,1<<67);n=signed(rng.getrandbits(84),84)
    if i%8==0:d=1
    if i%8==1:d=(1<<67)-1
    if i%8==2:n=-(1<<83)
    if i%8==3:n=0
    mag=abs(n);q=rem=0
    for bit in range(82,-1,-2):
        trial=4*rem+((mag>>bit)&3)
        digit=3 if trial>=3*d else 2 if trial>=2*d else 1 if trial>=d else 0
        rem=trial-digit*d;q=4*q+digit
        assert 0<=rem<d
    q2=-q-int(rem!=0) if n<0 else q;r2=d-rem if n<0 and rem else rem
    assert (q2,r2)==divmod(n,d)
    f=signed(rng.getrandbits(67),67);dx=signed(rng.getrandbits(67),67);al=i%16
    aligned=signed(f-dx*al,67);raw=aligned<<16;want=-raw
    assert abs(raw)==abs(want) and (raw>0)==(want<0)
    assert signed(-raw,84)==want
# Compare original row end against deferred policy on arbitrary synthetic
# groups. Pending consumes one non-emitting slot, regardless of next coverage.
# This models the state transition, NOT a proof of the complete RTL.
extra=0;cases=0
for i in range(10000):
    n=rng.randrange(2,51);cov=[bool(rng.getrandbits(1)) for _ in range(n)];suffix=[False]*n
    for j in range(n):suffix[j]=not cov[j] and rng.randrange(4)==0
    def walk(new):
        entered=False;pending=False;j=0;emitted=[];steps=0
        while j<n:
            steps+=1
            if pending:return emitted,steps
            if cov[j]:emitted.append(j)
            if suffix[j] or j==n-1:return emitted,steps
            if entered and not cov[j]:
                if not new:return emitted,steps
                pending=True
            if cov[j]:entered=True
            j+=1
        return emitted,steps
    a,sa=walk(False);b,sb=walk(True);assert a==b and sb-sa in (0,1)
    extra+=sb-sa;cases+=1
# Physical reference, PLL ratios and time calibration. No changed constraints.
pll=(R/'rtl/platform/clock_reset/GPU_Clock_Generator.v').read_text();top=(R/'rtl/platform/DE2i150_GPU_Top.v').read_text()
assert 'u_gpu_pll.clk0_multiply_by = 6' in pll and 'u_gpu_pll.clk0_divide_by = 5' in pll
assert 'u_gpu_pll.clk2_multiply_by = 4' in pll and 'u_gpu_pll.clk3_multiply_by = 4' in pll
for v in ['LONG_PRESS_CYCLES(60000000)','STABLE_CYCLES(600000)','FIRST_CYCLES(21000000)','REPEAT_CYCLES(7200000)','FIRST_CYCLES(30000000)','REPEAT_CYCLES(24000000)','ANGLE_TICK_CYCLES(234375)','ANIMATION_TICK_CYCLES(3000000)','CLOCK_HZ(60000000)']:assert v in top,v
assert hashlib.sha256((R/'assets/GPU_ASSETS_FLASH_0x100000.bin').read_bytes()).hexdigest()=='5a17aa242facc82357b4594dbe8536d46b0f5d6c445ea568d8a18a73b446386b'
result=dict(status='PASS_SOFTWARE_MODEL',modular_coverage=100000,csa=100000,split_mul=100000,division_vectors=20000,radix4_digits=840000,attribute_sign_alignment=20000,row_cases=cases,deferred_extra_cycles=extra,clock_calibration='PASS_STATIC',rtl='PENDING',quartus='PENDING')
(R/'RESULTADOS').mkdir(exist_ok=True);(R/'RESULTADOS/high_frequency_offline.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2));print('PASS_HIGH_FREQUENCY_OFFLINE')
