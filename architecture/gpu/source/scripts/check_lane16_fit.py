#!/usr/bin/env python3
"""Verify actual fitted RAM topology, not merely Verilog intent."""
from pathlib import Path
import json, re, sys


def inspect(path):
    text=Path(path).read_text(errors='replace')
    lines=text.splitlines()
    i=next(i for i,l in enumerate(lines) if l.strip().startswith('; Fitter RAM Summary'))
    rows=[]
    for line in lines[i+4:]:
        if not line.startswith(';'):
            break
        f=[x.strip() for x in line.split(';')]
        if len(f)>21 and f[19].isdigit() and f[5].isdigit():
            locations=re.findall(r'\bM9K_X\d+_Y\d+_N\d+\b',f[21])
            if len(set(locations))!=int(f[19]) or len(locations)!=len(set(locations)):
                raise ValueError('Localizacoes M9K incompletas/duplicadas em '+f[1])
            rows.append(dict(locations=locations,name=f[1],mode=f[3],a_depth=int(f[5]),a_width=int(f[6]),b_depth=int(f[7]) if f[7].isdigit() else 0,b_width=int(f[8]) if f[8].isdigit() else 0,m9k=int(f[19])))
    if not rows:
        raise ValueError('Fitter RAM Summary vazio ou formato desconhecido')
    tex=[r for r in rows if 'u_active_texture' in r['name']]
    z=[r for r in rows if 'u_zbuffer' in r['name'] and 'u_z9_m9k' in r['name']]
    fifo=[r for r in rows if 'u_gpu_cmd_fifo' in r['name']]
    match=re.search(r'(?m)^;\s*M9Ks\s*;\s*([\d,]+)\s*/\s*([\d,]+)',text)
    if not match: raise ValueError('Ocupacao total M9K nao encontrada')
    used,capacity=(int(x.replace(',','')) for x in match.groups())
    def physical(rs): return sorted({loc for r in rs for loc in r['locations']})
    tex_locs,z_locs,fifo_locs=map(physical,(tex,z,fifo))
    all_locs=physical(rows)
    other=[r for r in rows if r not in tex and r not in z and r not in fifo]
    other_locs=physical(other)
    result=dict(physical_m9k=len(all_locs),other_m9k=len(other_locs),other_locations=other_locs,used=used,capacity=capacity,texture=tex,zbuffer=z,command_fifo=fifo,
                texture_m9k=len(tex_locs),texture_report_row_sum=sum(r['m9k'] for r in tex),zbuffer_m9k=len(z_locs),command_fifo_m9k=len(fifo_locs))
    return result


def validate(r):
    errors=[]
    tex,z,fifo=r['texture'],r['zbuffer'],r['command_fifo']
    if len(tex)!=16 or not all(t['mode'].lower() in ('true dual port','bidirectional dual port','bidir dual port') and (t['a_depth'],t['a_width'],t['b_depth'],t['b_width'])==(4096,16,4096,16) for t in tex):
        errors.append('Esperadas 16 metades TDP 4096x16 (oito replicas, duas portas de leitura cada)')
    # Quartus may pack both halves into the same physical M9Ks; count unique locations.
    expected_halves={(rep,half) for rep in range(8) for half in range(2)}
    halves={}
    for t in tex:
        m=re.search(r'Gen_Replica\[(\d+)\].*Gen_Half\[(\d+)\]',t['name'])
        if m:
            k=tuple(map(int,m.groups()))
            if k in halves: errors.append('Metade de textura duplicada: '+str(k))
            halves[k]=set(t['locations'])
    if set(halves)!=expected_halves:
        errors.append('Topologia de oito replicas e duas metades nao confirmada')
    else:
        groups=[halves[(i,0)]|halves[(i,1)] for i in range(8)]
        if any(len(g)!=16 for g in groups) or len(set().union(*groups))!=128:
            errors.append('Esperados 16 M9K fisicos por replica, sem compartilhamento entre replicas')
    # Four logical banks, each containing 30 independent 1024x36 slices.
    expected={(b,s) for b in range(4) for s in range(30)}
    actual=[]
    for t in z:
        m=re.search(r'Gen_Bank\[(\d+)\].*Gen_Slice\[(\d+)\]',t['name'])
        if m:actual.append(tuple(map(int,m.groups())))
    if len(z)!=120 or len(actual)!=120 or set(actual)!=expected or not all(t['mode'].lower()=='simple dual port' and (t['a_depth'],t['a_width'],t['b_depth'],t['b_width'])==(1024,36,1024,36) for t in z):
        errors.append('Esperados 4 bancos Z9 x 30 slices 1024x36')
    if r['zbuffer_m9k']>512: errors.append('Z9 segmentado excede orcamento de 512 M9K')
    if len(fifo)!=1 or not all((t['a_depth'],t['a_width'],t['b_depth'],t['b_width'])==(512,164,512,164) for t in fifo):
        errors.append('Esperada FIFO de comandos 512x164')
    if r['used']>r['capacity'] or r['capacity']!=720: errors.append('Capacidade M9K inesperada/excedida')
    if r['texture_m9k']!=128: errors.append('Cache nao possui 128 M9K fisicos')
    if r['physical_m9k']!=r['used']: errors.append('Uniao das localizacoes fisicas diverge do total do Fitter')
    groups=[{loc for t in rs for loc in t['locations']} for rs in (tex,z,fifo)]+[set(r['other_locations'])]
    if sum(map(len,groups))!=len(set().union(*groups)):
        errors.append('Sobreposicao fisica inesperada entre subsistemas')
    return errors

if __name__=='__main__':
    try:
        r=inspect(sys.argv[1]);r['errors']=validate(r);r['status']='PASS' if not r['errors'] else 'FAIL'
        Path(sys.argv[2]).write_text(json.dumps(r,indent=2)+'\n')
        print(json.dumps(r,indent=2))
        sys.exit(0 if not r['errors'] else 1)
    except Exception as e:
        print('FAIL_LANE16_FIT',repr(e));sys.exit(1)
