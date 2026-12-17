#!/usr/bin/env python3
"""Aritmetica independente, nao simulacao do RTL nem prova de timing."""
from pathlib import Path
import random, hashlib
ROOT=Path(__file__).resolve().parents[1]
R=random.Random(570)
M64=(1<<64)-1
M67=(1<<67)-1
M84=(1<<84)-1

def compare_dda(d,ra,rb,sa,sb,qa,qb,da,db,base,delta):
    ca=(ra+sa)>=d; cb=(rb+sb)>=d
    ca2=ra>=d-sa; cb2=rb>=d-sb
    assert (ca,cb)==(ca2,cb2)
    # Quotient and remainder, with identical finite bit widths.
    assert ((qa+qb+ca)&M84,ra+sa-int(ca)*d)==((qa+qb+ca2)&M84,ra-(d-sa) if ca2 else ra+sa)
    assert ((qa+qb+cb)&M84,rb+sb-int(cb)*d)==((qa+qb+cb2)&M84,rb-(d-sb) if cb2 else rb+sb)
    correction=(0,db,da,da+db)[2*int(ca2)+int(cb2)]
    assert (base+delta+da*int(ca)+db*int(cb))&M64==((base+delta)+correction)&M64

def restoring(a,b,bits):
    q=r=0
    for start in range(0,48,bits):
        for k in range(start,min(start+bits,48)):
            shifted=(r<<1)|((a>>(47-k))&1)
            ge=shifted>=b
            r=shifted-b if ge else shifted
            q=(q<<1)|ge
    return q,r

def main():
    n=0
    for d in range(1,17):
        for r in range(d):
            for s in range(d):
                compare_dda(d,r,d-1-r,s,d-1-s,0,0,-65535,65535,2**63-1,-1);n+=1
    for i in range(50000):
        d=R.randrange(1,1<<67) if i%4 else R.choice([1,2,3,192,(1<<66),(1<<67)-1])
        rem=[R.randrange(d) for _ in range(4)]
        compare_dda(d,*rem,R.getrandbits(84),R.getrandbits(84),R.randrange(-(1<<32),1<<32),R.randrange(-(1<<32),1<<32),R.getrandbits(64),R.getrandbits(64));n+=1
        a,b,c=[R.randrange(-(1<<64),1<<64) for _ in range(3)]
        assert (a+b+c)&M67==(((a+b)&M67)+c)&M67
        a,b,c=[R.getrandbits(67) for _ in range(3)]
        assert (a+b+c)&M67==(((a+b)&M67)+c)&M67
    for i in range(4096):
        a=R.getrandbits(32)<<16
        b=R.getrandbits(32) or 1
        if i%8==0:b=R.choice([1,2,4096,4097,1<<31,(1<<32)-1])
        assert restoring(a,b,3)==restoring(a,b,4)==divmod(a,b)
    b=(ROOT/'assets/GPU_ASSETS_FLASH_0x100000.bin').read_bytes()
    assert hashlib.sha256(b).hexdigest()=='5a17aa242facc82357b4594dbe8536d46b0f5d6c445ea568d8a18a73b446386b'
    print(f'PASS_ARITHMETIC DDA={n} area_edge=50000 divider=4096 assets_sha256=OK (modelo Python; RTL pendente)')
if __name__=='__main__': main()
