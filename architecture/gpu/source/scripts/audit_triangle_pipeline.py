"""Independent cycle-level software model of the four-stage ownership protocol.
Not RTL simulation; checks ordering, invalid tokens, independent backpressure.
"""
from pathlib import Path
import random,json
ROOT=Path(__file__).resolve().parents[1]

def run_case(rng,n):
    # Each token carries a unique face ID and payload, including invalid tokens.
    tokens=[(i,rng.randrange(1,30),rng.randrange(1,25),rng.randrange(1,50),rng.randrange(1,9),rng.random()>.15,rng.random()>.15,rng.getrandbits(224)) for i in range(n)]
    v=s=a=r=None;issued=0;retired=[];cycles=0;overlap=0;triple=0;quad=0
    while len(retired)<n:
        cycles+=1; assert cycles<10000*n
        overlap+=sum(x is not None for x in (v,s,a,r))>=2
        triple+=sum(x is not None for x in (v,s,a,r))>=3
        quad+=all(x is not None for x in (v,s,a,r))
        # Transfers are based exclusively on pre-edge occupancy.
        nv,ns,na,nr=v,s,a,r
        if v is None and issued<n and rng.random()<.8:
            t=tokens[issued];nv=(t,t[1]);issued+=1
        elif v is not None:
            t,left=v
            if left>0:nv=(t,left-1)
            elif s is None:ns=(t,t[2] if t[5] else 0);nv=None
        if s is not None:
            t,left=s
            if left>0:ns=(t,left-1)
            elif a is None:na=(t,43 if t[5] and t[6] else 1);ns=None
        if a is not None:
            t,left=a
            if left>0:na=(t,left-1)
            elif r is None:nr=(t,(t[3] if t[5] and t[6] else 1),t[4]);na=None
        if r is not None:
            t,left,drain=r
            if left>0:
                if rng.random()<.65:nr=(t,left-1,drain)
            elif drain>0:
                if rng.random()<.65:nr=(t,0,drain-1)
            else:
                assert t==tokens[len(retired)];retired.append(t);nr=None
        v,s,a,r=nv,ns,na,nr
        active=[x[0][0] for x in (r,a,s,v) if x is not None]
        assert active==list(range(len(retired),issued)),(active,issued,len(retired))
    assert retired==tokens and v is s is a is r is None
    return cycles,overlap,triple,quad

def prefetch_case(rng,base,count,frames=2):
    # Independent cycle model: ordered request/response window, credit per face,
    # physical ring, registered output head, and frame wrap.
    from collections import deque
    def physical(logical):
        assert 0<=logical<0xc0000
        return logical+(0x20000 if logical<0x60000 else 0x40000)
    flight=deque(); ring=[None]*32; head=None; partial=[]
    wr=rd=reserved=complete=0; issued=consumed=cycles=0; peak=0
    total=count*frames
    while consumed<total:
        cycles+=1; assert cycles<10000*total
        start_face=(issued%7==0)
        send=(issued<total*7 and issued//(count*7)==consumed//count and len(flight)<8 and (not start_face or reserved<32) and rng.random()<.85)
        receive=bool(flight) and rng.random()<.45
        take=head is not None and rng.random()<.65
        pop=complete>0 and (head is None or take)
        if take:
            idx=consumed%count
            assert head==tuple(physical(base+7*idx+j) for j in range(7))
            consumed+=1;head=None
        if pop:
            assert ring[rd] is not None
            head=ring[rd];ring[rd]=None;rd=(rd+1)%32;complete-=1
        if receive:
            partial.append(flight.popleft())
            if len(partial)==7:
                assert ring[wr] is None
                ring[wr]=tuple(partial);partial=[];wr=(wr+1)%32;complete+=1
        if send:
            flight.append(physical(base+(issued//7%count)*7+issued%7));issued+=1
        reserved+=int(send and start_face)-int(take)
        assert 0<=reserved<=32 and 0<=complete<=32 and len(flight)<=8
        assert complete==sum(x is not None for x in ring)
        peak=max(peak,len(flight))
        if take and consumed%count==0:
            assert not flight and not partial and reserved==0 and complete==0 and head is None
            wr=rd=0
    assert not flight and not partial and reserved==0 and complete==0 and head is None
    return consumed,peak

def audit_prefetch(rng):
    import struct
    raw=(ROOT/'assets/GPU_ASSETS_FLASH_0x100000.bin').read_bytes()
    w=struct.unpack('<%dI'%(len(raw)//4),raw)
    # Every real geometry address stays within mapped regions, and the
    # animated models (including ID24) use the unchanged pose path.
    faces=0; animation_groups={}
    for i in range(25):
        base,count=w[4+4*i:6+4*i]
        assert 0<base and base+7*count<=len(w)
        groups=sum(bool(w[base+7*j+6]>>22) for j in range(count))
        if i>=21: animation_groups[i]=groups
        faces+=count
    assert animation_groups[24]>0 and faces==90590
    cases=120; checked=0; peak=0
    for i in range(cases):
        count=rng.randrange(1,101);base=0x5fff0 if i%2==0 else rng.randrange(100,0xb0000)
        n,m=prefetch_case(rng,base,count)
        checked+=n;peak=max(peak,m)
    assert peak==8
    return dict(cases=cases,faces_checked=checked,peak_outstanding=peak,asset_faces=faces,animation_groups=animation_groups)

def prefetch_case(rng,base,count,frames=2):
    # Independent cycle model: ordered request/response window, credit per face,
    # physical ring, registered output head, and frame wrap.
    from collections import deque
    def physical(logical):
        assert 0<=logical<0xc0000
        return logical+(0x20000 if logical<0x60000 else 0x40000)
    flight=deque(); ring=[None]*32; head=None; partial=[]
    wr=rd=reserved=complete=0; issued=consumed=cycles=0; peak=0
    total=count*frames
    while consumed<total:
        cycles+=1; assert cycles<10000*total
        start_face=(issued%7==0)
        send=(issued<total*7 and len(flight)<8 and (not start_face or reserved<32) and rng.random()<.85)
        receive=bool(flight) and rng.random()<.45
        take=head is not None and rng.random()<.65
        pop=complete>0 and (head is None or take)
        if take:
            idx=consumed%count
            assert head==tuple(physical(base+7*idx+j) for j in range(7))
            consumed+=1;head=None
        if pop:
            assert ring[rd] is not None
            head=ring[rd];ring[rd]=None;rd=(rd+1)%32;complete-=1
        if receive:
            partial.append(flight.popleft())
            if len(partial)==7:
                assert ring[wr] is None
                ring[wr]=tuple(partial);partial=[];wr=(wr+1)%32;complete+=1
        if send:
            flight.append(physical(base+(issued//7%count)*7+issued%7));issued+=1
        reserved+=int(send and start_face)-int(take)
        assert 0<=reserved<=32 and 0<=complete<=32 and len(flight)<=8
        assert complete==sum(x is not None for x in ring)
        peak=max(peak,len(flight))
    assert not flight and not partial and reserved==0 and complete==0 and head is None
    return consumed,peak

def audit_prefetch(rng):
    import struct
    raw=(ROOT/'assets/GPU_ASSETS_FLASH_0x100000.bin').read_bytes()
    w=struct.unpack('<%dI'%(len(raw)//4),raw)
    # Every real geometry address stays within mapped regions, and the
    # animated models (including ID24) use the unchanged pose path.
    faces=0; animation_groups={}
    for i in range(25):
        base,count=w[4+4*i:6+4*i]
        assert 0<base and base+7*count<=len(w)
        groups=sum(bool(w[base+7*j+6]>>22) for j in range(count))
        if i>=21: animation_groups[i]=groups
        faces+=count
    assert animation_groups[24]>0 and faces==90590
    cases=120; checked=0; peak=0
    for i in range(cases):
        count=rng.randrange(1,101);base=0x5fff0 if i%2==0 else rng.randrange(100,0xb0000)
        n,m=prefetch_case(rng,base,count)
        checked+=n;peak=max(peak,m)
    assert peak==8
    return dict(cases=cases,faces_checked=checked,peak_outstanding=peak,asset_faces=faces,animation_groups=animation_groups)

def main():
    rng=random.Random(511);tot=[0,0,0,0];faces=0
    for _ in range(400):
        n=rng.randrange(1,150);faces+=n
        c=run_case(rng,n);tot=[a+b for a,b in zip(tot,c)]
    assert tot[1]>0 and tot[2]>0 and tot[3]>0
    # Verify the restoring quotient algorithm against exact integer arithmetic.
    for _ in range(10000):
        slots=rng.randrange(1,1000000);covered=rng.randrange(slots+1)
        rem=covered*100;trial=slots*64;q=0
        for bit in (64,32,16,8,4,2,1):
            if rem>=trial:rem-=trial;q|=bit
            trial>>=1
        assert q==covered*100//slots
    data={'status':'PASS_SOFTWARE_MODEL','scenarios':400,'faces':faces,'cycles':tot[0],'overlap_cycles':tot[1],'three_or_more_inflight_cycles':tot[2],'four_inflight_cycles':tot[3],'ratio_cases':10000,'prefetch':audit_prefetch(rng),'prefetch':audit_prefetch(rng),'rtl_simulation':'PENDING','quartus':'PENDING'}
    (ROOT/'RESULTADOS').mkdir(exist_ok=True);(ROOT/'RESULTADOS/triangle_pipeline_offline.json').write_text(json.dumps(data,indent=2)+'\n')
    print(json.dumps(data,indent=2));print('PASS_PIPELINE_SOFTWARE_MODEL (not RTL simulation)')
if __name__=='__main__':main()
