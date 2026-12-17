#!/usr/bin/env python3
"""Independent finite-width arithmetic / completion models, not RTL simulation."""
from pathlib import Path
import random,json
R=Path(__file__).resolve().parents[1]
M84=(1<<84)-1; M64=(1<<64)-1
rng=random.Random(513)

def division(n,d):
    if not d:return (0,0,0)
    mag=abs(n)
    sel=[(mag>>(84-8*i)==0 if i else True) and (((mag>>(76-8*i))&255)!=0 if i<10 else True) for i in range(11)]
    assert sum(sel)==1
    i=sel.index(True);skip=i*8;sh=(mag<<skip)&M84
    if mag==0:return (0,0,2)
    q=r=0
    for _ in range(42-skip//2):
        for k in (83,82):
            rem=(r<<1)|((sh>>k)&1);ge=int(rem>=d)
            r=rem-ge*d;q=((q<<1)|ge)&M84
        sh=(sh<<2)&M84
    if n<0:q=-q-int(r!=0);r=(-r)%d
    return q,r,44-skip//2

def add(a,b,d,ds):
    qa,qb,ra,rb,*vals=a;xa,xb,sa,sb,*steps=b
    ca=int(ra>=d-sa);cb=int(rb>=d-sb)
    ra2=ra-(d-sa) if ca else ra+sa
    rb2=rb-(d-sb) if cb else rb+sb
    return ((qa+xa+ca)&M84,(qb+xb+cb)&M84,ra2,rb2,*((v+w+ca*x+cb*y)&M64 for v,w,(x,y) in zip(vals,steps,ds)))

def main():
    vectors=[(0,1),(-(1<<83),1),((1<<83)-1,(1<<67)-1),(1,0)]
    for i in range(83):
        for n in (1<<i,-(1<<i),(1<<i)-1,-((1<<i)-1)):
            for d in (1,3,(1<<67)-1):vectors.append((n,d))
    for _ in range(30000):
        b=rng.randrange(1,84); n=rng.randrange(-(1<<b),(1<<b));d=rng.choice([1,2,3,(1<<67)-1,rng.randrange(1,1<<67)])
        vectors.append((n,d))
    latency=set(); total=0
    for n,d in vectors:
        q,r,c=division(n,d)
        assert (q,r)==(divmod(n,d) if d else (0,0)),(n,d,q,r)
        if d:
            assert c==(2 if n==0 else 44-4*((84-abs(n).bit_length())//8))
            latency.add(c);total+=c
    assert latency=={2,4,8,12,16,20,24,28,32,36,40,44}
    # Six independent completion pulses, including simultaneous and distinct
    # cycles. Capture must occur exactly once at the latest pulse.
    batches=5000; distinct=0
    for _ in range(batches):
        times=[rng.choice(tuple(sorted(latency))) for _ in range(6)];seen=0;complete=[]
        distinct+=len(set(times))>1
        for cycle in range(1,max(times)+2):
            mask=sum(1<<i for i,t in enumerate(times) if cycle==t)
            if seen!=63:
                seen|=mask
                if seen==63:complete.append(cycle)
        assert complete==[max(times)]
    checks=0;carry_set=set()
    for _ in range(10000):
        d=rng.choice([1,2,3,1<<66,(1<<67)-1,rng.randrange(1,1<<67)])
        na,nb=[rng.randrange(-(1<<83),1<<83) for _ in range(2)]
        ds=[(rng.randrange(-65535,65536),rng.randrange(-65535,65536))]+[(rng.randrange(-(1<<32)+1,1<<32),rng.randrange(-(1<<32)+1,1<<32)) for _ in range(2)]
        def exact(k):
            a,ra=divmod(k*na,d);b,rb=divmod(k*nb,d)
            return (a&M84,b&M84,ra,rb,*((a*x+b*y)&M64 for x,y in ds))
        tree={1:exact(1)};seq=tree[1]
        for base in (1,2,4,8):
            for left in range(1,base+1):
                a,b=tree[left],tree[base];carry_set.add((int(a[2]>=d-b[2]),int(a[3]>=d-b[3])))
                tree[base+left]=add(a,b,d,ds)
        for k in range(2,17):
            seq=add(seq,tree[1],d,ds);assert seq==tree[k]==exact(k);checks+=1
        jump=add(tree[16],tree[16],d,ds);jump=add(jump,jump,d,ds)
        assert jump==exact(64);checks+=1
    assert len(carry_set)==4
    out={'status':'PASS_SOFTWARE_MODEL','division_vectors':len(vectors),'latencies':sorted(latency),'six_divider_batches':batches,'distinct_completion_batches':distinct,'offset_and_jump_checks':checks,'carry_combinations':len(carry_set),'build_cycles_legacy':15,'build_cycles_parallel':8,'rtl':'PENDING','quartus':'PENDING','note':'synthetic vectors; not measured real model distribution'}
    (R/'RESULTADOS').mkdir(exist_ok=True);(R/'RESULTADOS/fast_attribute_offline.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out,indent=2));print('PASS_FAST_ATTRIBUTE_SOFTWARE_MODEL')
if __name__=='__main__':main()
