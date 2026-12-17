#!/usr/bin/env python3
"""Independent software protocol model, NOT RTL simulation or FPGA proof."""
from pathlib import Path
import hashlib, json, random
ROOT=Path(__file__).resolve().parents[1]

def command(bank,addr,data,mask,burst=0,fence=0):
    return (fence<<55)|(bank<<54)|(addr<<37)|(data<<5)|(mask<<1)|burst

def pack(bank,addr,data,mask):
    first=command(bank,addr,data&0xffffffff,mask&15)
    for j in range(1,4):
        first|=(((data>>(32*j))&0xffffffff)<<4|((mask>>(4*j))&15))<<(56+36*(j-1))
    return first

def step(word,cursor,ready):
    # Bit-level model of the encoded FIFO head and selection policy.
    special=bool((word>>55)&1 or word&1)
    masks=[(word>>k)&15 for k in (1,56,92,128)]
    present=sum((m!=0)<<j for j,m in enumerate(masks))
    pending=present & (15<<cursor)
    selected=next((j for j in range(4) if pending&(1<<j)),3)
    last=not(pending&~(1<<selected))
    addr=((word>>37)&0x1ffff)+selected
    payload=(word>>(1 if selected==0 else 56+36*(selected-1)))&((1<<36)-1)
    out=(word&((1<<56)-1)) if special else command((word>>54)&1,addr,payload>>4,payload&15)
    valid=special or bool(pending)
    pop=ready if special else not pending or (ready and last)
    next_cursor=0 if pop else selected+1 if valid and ready else cursor
    return valid,out,pop,next_cursor

def main():
    rnd=random.Random(590)
    transactions=0; stalled=0
    for mask in range(65536):
        addr=(mask%30000)*4;bank=mask&1;data=rnd.getrandbits(128)
        p=pack(bank,addr,data,mask)
        oracle=[command(bank,addr+j,(data>>(32*j))&0xffffffff,(mask>>(4*j))&15) for j in range(4) if (mask>>(4*j))&15]
        got=[];cur=0;held=None
        while True:
            ready=rnd.randrange(4)!=0
            valid,out,pop,nxt=step(p,cur,ready)
            if held is not None:assert valid and out==held
            held=out if valid and not ready else None
            stalled+=held is not None
            if valid and ready:got.append(out)
            if pop:assert nxt==0;break
            cur=nxt
        assert got==oracle,(mask,got,oracle)
        transactions+=len(got)
    for c in (command(1,0,0,0,fence=1),command(1,119996,0x72727272,15,burst=1),command(1,119999,0x72727272,15)):
        assert step(c,0,False)==(True,c,False,0)
        assert step(c,0,True)==(True,c,True,0)
    for y in range(600):
        for x in range(0,800,16):
            z_group=y*50+x//16;fb_word=y*200+x//4
            assert 0<=z_group<30000 and 0<=fb_word<=119996
            assert 4*z_group==fb_word
    assert (ROOT/'assets/GPU_ASSETS_FLASH_0x100000.bin').is_file()
    assert hashlib.sha256((ROOT/'assets/GPU_ASSETS_FLASH_0x100000.bin').read_bytes()).hexdigest()=='5a17aa242facc82357b4594dbe8536d46b0f5d6c445ea568d8a18a73b446386b'
    out={'status':'PASS_SOFTWARE_MODEL','masks':65536,'word_transactions':transactions,'stalled_cycles':stalled,'groups_checked':30000,'texture':'16x4096x16 TDP halves; actual Fitter and vendor simulation pending','rtl_simulation':'PENDING','quartus':'PENDING'}
    (ROOT/'RESULTADOS').mkdir(exist_ok=True)
    (ROOT/'RESULTADOS/lane16_offline.json').write_text(json.dumps(out,indent=2)+'\n')
    print(json.dumps(out,indent=2));print('PASS_LANE16_SOFTWARE_MODEL (not RTL simulation)')
if __name__=='__main__':main()
