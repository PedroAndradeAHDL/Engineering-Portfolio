#!/usr/bin/env python3
"""Independent software model: signed edge tests and exact Euclidean DDA jumps."""
import random,json
from pathlib import Path
R=Path(__file__).resolve().parents[1]
rng=random.Random(512)
def inside(e,tl):return e<0 or (e==0 and tl)
def combine(a,b,d,da,db):
    qa,qb,ra,rb,p=a; xa,xb,sa,sb,t=b
    ca,ra=divmod(ra+sa,d);cb,rb=divmod(rb+sb,d)
    return qa+xa+ca,qb+xb+cb,ra,rb,(p+t+ca*da+cb*db)&((1<<64)-1)
def walk(pts,lanes,flags):
    ax,ay=pts[0];bx,by=pts[1];cx,cy=pts[2]
    d=(bx-ax)*(cy-ay)-(by-ay)*(cx-ax)
    if d<=0:return None
    lo=max(0,min(ax,bx,cx));hi=min(799,max(ax,bx,cx));yl=max(0,min(ay,by,cy));yh=min(599,max(ay,by,cy))
    if lo>hi or yl>yh:return None
    x0=lo//lanes*lanes
    edges=[(v[1]-u[1],u[0]-v[0],u[0],u[1]) for u,v in zip(pts,pts[1:]+pts[:1])]
    def E(x,y):return tuple(a*(x-xb)+b*(y-yb) for a,b,xb,yb in edges)
    def mask(x,y):return sum(1<<i for i in range(lanes) if lo<=x+i<=hi and all(inside(e,t) for e,t in zip(E(x+i,y),flags)))
    dx=[e[0] for e in edges];ref=[];opt=[];groups=steps=jumps=ends=0
    da,db=rng.randrange(-2**32,2**32),rng.randrange(-2**32,2**32)
    def inc(a,b):
        qa,ra=divmod(a,d);qb,rb=divmod(b,d);return qa,qb,ra,rb,(qa*da+qb*db)&((1<<64)-1)
    shift=inc(-dx[1]*65536*lanes,-dx[2]*65536*lanes)
    two=combine(shift,shift,d,da,db);four=combine(two,two,d,da,db)
    for y in range(yl,yh+1):
        for x in range(x0,hi+1,lanes):
            m=mask(x,y);groups+=1
            if m:ref.append((x,y,m))
        x=x0;entered=False;e=E(x,y);state=inc(-e[1]*65536,-e[2]*65536)
        while x<=hi:
            steps+=1;m=mask(x,y);assert state==inc(-e[1]*65536,-e[2]*65536)
            if m:opt.append((x,y,m))
            suffix=any(not inside(v,t) and a>=0 for v,t,a in zip(e,flags,dx))
            if suffix or (entered and not m):
                assert not m
                ends+=1;break
            if x+lanes>hi:break
            jump=not entered and x+4*lanes<=hi and any(not inside(v,t) and not inside(v+(4*lanes-1)*a,t) for v,t,a in zip(e,flags,dx))
            if jump:
                assert all(not mask(x+k*lanes,y) for k in range(4));jumps+=1
                n=4;state=combine(state,four,d,da,db)
            else:
                n=1;state=combine(state,shift,d,da,db)
            entered|=bool(m);x+=lanes*n;e=tuple(v+a*lanes*n for v,a in zip(e,dx));assert e==E(x,y)
    assert ref==opt
    return groups,steps,jumps,ends,len(opt)
def main():
    totals=[0]*5;count=0
    for i in range(450):
        x=rng.randrange(-60,750);y=rng.randrange(-30,580)
        pts=[(x+rng.randrange(0,220),y+rng.randrange(0,38)) for _ in range(3)]
        a,b,c=pts
        if (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])<0:pts[1],pts[2]=pts[2],pts[1]
        q=walk(pts,[4,8,16][i%3],[bool(rng.randrange(2)) for _ in range(3)])
        if q:count+=1;totals=[a+b for a,b in zip(totals,q)]
    assert totals[2]>0 and totals[3]>0 and totals[1]<totals[0]
    for _ in range(20000):
        d=rng.randrange(1,1<<67);da,db=rng.randrange(-2**32,2**32),rng.randrange(-2**32,2**32)
        def rep(n,m):
            a,r=divmod(n,d);b,s=divmod(m,d);return a,b,r,s,(a*da+b*db)&((1<<64)-1)
        n,m,x,y=[rng.randrange(-(1<<75),1<<75) for _ in range(4)]
        step=rep(x,y);double=combine(step,step,d,da,db);four=combine(double,double,d,da,db)
        assert combine(rep(n,m),four,d,da,db)==rep(n+4*x,m+4*y)
    out=dict(status='PASS_SOFTWARE_MODEL',triangles=count,bbox_groups=totals[0],adaptive_steps=totals[1],jump4=totals[2],early_rows=totals[3],nonempty_groups=totals[4],dda_cases=20000,rtl='PENDING',quartus='PENDING')
    (R/'RESULTADOS').mkdir(exist_ok=True);(R/'RESULTADOS/adaptive_raster_offline.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out,indent=2));print('PASS_ADAPTIVE_RASTER_SOFTWARE_MODEL')
if __name__=='__main__':main()
