#!/usr/bin/env python3
"""Gate de empacotamento de IO. Nao aceita ausencia de linha como PASS."""
import sys
from pathlib import Path

def main():
    report=Path(sys.argv[1]); out=Path(sys.argv[2]);out.parent.mkdir(parents=True,exist_ok=True)
    expected={f'FS_DQ[{i}]':('Input Register','Output Register','Output Enable Register') for i in range(32)}
    expected.update({p:('Output Register',) for p in [*(f'FS_ADDR[{i}]' for i in range(2,21)),*(f'SSRAM_BE[{i}]' for i in range(4)),'SSRAM0_CE_N','SSRAM1_CE_N','SSRAM_OE_N','SSRAM_WE_N','SSRAM_ADSC_N','SSRAM_ADV_N']})
    found={};header=[]
    for line in report.read_text(errors='replace').splitlines():
        if not line.lstrip().startswith(';'):continue
        cells=[c.strip() for c in line.split(';')[1:-1]]
        if cells and cells[0]=='Name':header=cells
        elif cells and cells[0] in expected and 'Output Register' in header and 'Pin #' in header and len(cells)==len(header):
            found[cells[0]]=dict(zip(header,cells))
    failures=[];lines=[]
    for pin,keys in expected.items():
        for key in keys:
            v=found.get(pin,{}).get(key,'MISSING')
            lines.append(f'{pin},{key},{v}')
            if v.lower()!='yes':failures.append(f'{pin}: {key}={v}')
    out.write_text('\n'.join(['pin,property,value']+lines+['','FAILURES='+str(len(failures))]+failures)+'\n')
    print('IO REGISTER PACKING:',len(lines),'checks;',len(failures),'failures')
    if failures:print('\n'.join(failures[:15]));return 2
    return 0
if __name__=='__main__':sys.exit(main())
