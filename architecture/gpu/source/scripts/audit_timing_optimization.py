#!/usr/bin/env python3
"""Software models of the two V5.12.1 rewrites; not RTL simulation or STA."""
from pathlib import Path
import random,json
from collections import deque
R=Path(__file__).resolve().parents[1]
rng=random.Random(5121)
M84=(1<<84)-1;M64=(1<<64)-1

def advance(base,step,den,ds):
    a,b,ra,rb,z,u,v=base
    qa,qb,sa,sb,dz,du,dv=step
    ca=int(ra>=den-sa);cb=int(rb>=den-sb)
    return ((a+qa+ca)&M84,(b+qb+cb)&M84,(ra+sa)%den,(rb+sb)%den,*((x+y+ca*d0+cb*d1)&M64 for x,y,(d0,d1) in zip((z,u,v),(dz,du,dv),ds)))

def main():
    carries=set();n=30000
    for _ in range(n):
        den=rng.choice([1,2,3,(1<<67)-1,rng.randrange(1,1<<67)])
        def val():return (rng.randrange(1<<84),rng.randrange(1<<84),rng.randrange(den),rng.randrange(den),*[rng.randrange(1<<64) for _ in range(3)])
        base,normal,jump=val(),val(),val()
        ds=[(rng.randrange(-2**32,2**32),rng.randrange(-2**32,2**32)) for _ in range(3)]
        candidates=[advance(base,s,den,ds) for s in (normal,jump)]
        for k,s in enumerate((normal,jump)):
            ca,ra=divmod(base[2]+s[2],den);cb,rb=divmod(base[3]+s[3],den)
            expected=((base[0]+s[0]+ca)&M84,(base[1]+s[1]+cb)&M84,ra,rb,*((x+y+ca*d0+cb*d1)&M64 for x,y,(d0,d1) in zip(base[4:],s[4:],ds)))
            assert candidates[k]==expected
            carries.add((ca,cb))
    assert len(carries)==4
    # Independent deque reference; registered credit only; no look-ahead ready.
    head=tail=None;count=0;ref=deque();transitions=set();pushes=pops=flushes=0
    for i in range(150000):
        if i%997==0:
            count=0;head=tail=None;ref.clear();flushes+=1
        valid=bool(rng.getrandbits(1));ready=bool(rng.getrandbits(1));data=rng.getrandbits(164)
        in_ready=count!=2;out_valid=count!=0
        assert in_ready==(len(ref)<2) and out_valid==bool(ref)
        if out_valid:assert head==ref[0]
        push=valid and in_ready;pop=ready and out_valid
        transitions.add((count,push,pop))
        if pop:assert ref.popleft()==head;pops+=1
        if push:ref.append(data);pushes+=1
        if push and pop:assert count==1;head=data
        elif push:
            if count==0:head=data
            else:tail=data
            count+=1
        elif pop:
            if count==2:head=tail
            count-=1
        assert count==len(ref)
        if count==2:assert list(ref)==[head,tail]
        elif count==1:assert list(ref)==[head]
    assert transitions=={(0,False,False),(0,True,False),(1,False,False),(1,True,False),(1,False,True),(1,True,True),(2,False,False),(2,False,True)}
    # Continuous downstream flow after first fill: one group/cycle.
    count=1
    for _ in range(1024):
        push=count!=2;pop=count!=0
        assert push and pop
        count+=int(push)-int(pop)
    result=dict(status='PASS_SOFTWARE_MODEL',dda_vectors=n,dda_candidate_checks=2*n,carry_combinations=len(carries),elastic_cycles=150000,elastic_transitions=len(transitions),pushes=pushes,pops=pops,reset_events=flushes,continuous_cycles=1024,rtl='PENDING',quartus='PENDING')
    (R/'RESULTADOS').mkdir(exist_ok=True)
    (R/'RESULTADOS/timing_optimization_offline.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2));print('PASS_TIMING_OPTIMIZATION_SOFTWARE_MODEL')
if __name__=='__main__':main()
