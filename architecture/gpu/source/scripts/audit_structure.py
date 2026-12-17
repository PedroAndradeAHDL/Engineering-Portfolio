#!/usr/bin/env python3
"""Static source and dependency audit, not a Verilog compiler or equivalence proof."""
from pathlib import Path
import re, json, hashlib, collections, runpy
R=Path(__file__).resolve().parents[1]

def tokens(text):
    rx=r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/|[A-Za-z_$][\w$]*|\S'
    return [m.group() for m in re.finditer(rx,text,re.S) if not m.group().startswith(('//','/*'))]

def closing(ts,i):
    assert ts[i]=='(', (i,ts[i]); n=1
    for k in range(i+1,len(ts)):
        n+=(ts[k]=='(')-(ts[k]==')')
        if not n:return k
    raise AssertionError('Unclosed parenthesis')

def split_top(ts):
    depth=0; part=[];out=[]
    for x in ts:
        if x==',' and depth==0:out.append(part);part=[];continue
        if x in ('(','[','{'):depth+=1
        if x in (')',']','}'):depth-=1
        part.append(x)
    if part:out.append(part)
    return out

def header_names(ts,params=False):
    out=set()
    for part in split_top(ts):
        if "=" in part:part=part[:part.index("=")]
        if part:
            assert re.fullmatch(r'[A-Za-z_$][\w$]*',part[-1]),part
            out.add(part[-1])
    return out

def definitions(paths):
    defs={}
    for path in paths:
        ts=tokens(path.read_text(encoding='utf8'))
        for i,t in enumerate(ts):
            if t!='module':continue
            name=ts[i+1]; j=i+2; params=set(); ports=set()
            if ts[j]=='#':
                k=closing(ts,j+1); params=header_names(ts[j+2:k],True);j=k+1
            if ts[j]=='(':
                k=closing(ts,j);ports=header_names(ts[j+1:k]);j=k+1
            assert ts[j]==';',(path,name,ts[j])
            end=ts.index('endmodule',j)
            assert name not in defs,('duplicate',name)
            defs[name]=(params,ports,ts[j+1:end],path)
    return defs

def associations(ts):
    return {p[1] for p in split_top(ts) if len(p)>2 and p[0]=='.' and p[2]=='('}

def instances(defs):
    result=[]
    for owner,(_,_,ts,path) in defs.items():
        for i,target in enumerate(ts):
            if target not in defs or i+2>=len(ts):continue
            j=i+1;pars=set()
            if ts[j]=='#' and ts[j+1]=='(':
                k=closing(ts,j+1);pars=associations(ts[j+2:k]);j=k+1
            if j+1>=len(ts) or not re.fullmatch(r'[A-Za-z_$][\w$]*',ts[j]) or ts[j+1]!='(':continue
            inst=ts[j];k=closing(ts,j+1);ports=associations(ts[j+2:k]);
            assert pars<=defs[target][0],(owner,target,inst,'unknown parameters',pars-defs[target][0])
            assert ports<=defs[target][1],(owner,target,inst,'unknown ports',ports-defs[target][1])
            result.append((owner,target,inst))
    return result

def main():
    qsf=(R/'_GPU.qsf').read_text();names=re.findall(r'^set_global_assignment -name VERILOG_FILE "([^"\n]+)"$',qsf,re.M)
    files=[R/n for n in names]; assert len(files)==len(set(files))==66 and all(p.is_file() for p in files)
    assert set(files)==set((R/'rtl').rglob('*.v'))
    defs=definitions(files);assert len(defs)==66
    for name,(_,_,_,p) in defs.items():assert p.stem==name,(name,p)
    top=re.search(r'(?m)^set_global_assignment -name TOP_LEVEL_ENTITY (\w+)',qsf).group(1);assert top in defs
    graph=instances(defs);reach={top}
    while True:
        nxt=reach|{b for a,b,_ in graph if a in reach}
        if nxt==reach:break
        reach=nxt
    assert reach==set(defs),('unreachable',set(defs)-reach)
    fl=[l.strip() for l in (R/'verification/rtl.f').read_text().splitlines() if l.strip()]
    assert fl[:len(names)]==names and len(fl)==len(set(fl))
    models=[R/n for n in fl[len(names):]];assert set(models)==set((R/'verification/models').glob('*.v'))
    tbs=sorted((R/'verification/tb').glob('*.v'));assert len(tbs)==42
    simdefs=definitions(files+models+tbs);simgraph=instances(simdefs)
    for f in files+models+tbs:
        text=f.read_text()
        for path in re.findall(r'\$readmem[hb]\s*\(\s*"([^"]+)"',text):assert (R/path).is_file(),(f,path)
    # Board and solver settings remain frozen for the explicit V517 optimization profile.
    # Only a numerical Fitter seed may vary; it is not a board assignment.
    seeds=[l.strip() for l in qsf.splitlines() if re.match(r'^\s*set_global_assignment\s+-name\s+SEED\b',l,re.I)]
    assert len(seeds)<=1 and all(re.fullmatch(r'set_global_assignment -name SEED [1-9][0-9]*',l,re.I) for l in seeds), 'Invalid Fitter seed'
    assignments=[l.strip() for l in qsf.splitlines() if l.startswith(('set_location_assignment ','set_instance_assignment ','set_global_assignment ')) and not re.match(r'set_global_assignment -name (TOP_LEVEL_ENTITY|SDC_FILE|VERILOG_FILE|SEED)\b',l)]
    partition='set_instance_assignment -name PARTITION_HIERARCHY root_partition -to | -section_id Top'
    if assignments.count(partition)==1:
        assignments=[l for l in assignments if l!=partition]+[partition]
    digest=hashlib.sha256(('\n'.join(assignments)+'\n').encode()).hexdigest()
    expected=json.loads((R/'docs/architecture_manifest.json').read_text())
    assert digest==expected['board_assignments_sha256'], 'QSF non-source assignments changed'
    new_pins=['set_location_assignment PIN_C30 -to SW16','set_instance_assignment -name IO_STANDARD "2.5 V" -to SW16']
    assert all(assignments.count(p)==1 for p in new_pins)
    profile=expected['timing_optimization_profile']
    assert len(profile)==4 and all(assignments.count(p)==1 for p in profile), 'Optimization profile missing or duplicated'
    previous=[p for p in assignments if p not in profile]
    assert hashlib.sha256(('\n'.join(previous)+'\n').encode()).hexdigest()==expected['pre_optimization_board_assignments_sha256'], 'Unexpected changes beyond optimization profile'
    old=[p for p in previous if p not in new_pins]
    assert hashlib.sha256(('\n'.join(old)+'\n').encode()).hexdigest()==expected['baseline_board_assignments_sha256']
    assert {p.stem for p in tbs}==set(expected['testbench_roots'])
    assert set(defs)==set(expected['rtl_modules']), 'Unexpected RTL module set'
    # CDC paths in SDC and STA are both updated to the new module types.
    sdc=(R/'constraints/GPU.sdc').read_text();sta=(R/'scripts/run_sta.tcl').read_text()
    for key in ('Scene_Render_System:u_demo|Asset_System:Gen_BootSystem.u_boot_system','Scene_Render_System:u_demo|GPU:u_gpu|SSRAM_Framebuffer_System:u_external_video'):
        assert key in sdc and key in sta,key
    for key in ('RESET_SYNC_CLEAR_COUNT','VIDEO_CDC_FIRST_STAGE_COUNT','BOOT_SWAP_CDC_FIRST_STAGE_COUNT'):
        assert key in sdc and key in (R/'scripts/run_quartus.py').read_text()
    result={'status':'PASS_STATIC','rtl_modules':len(defs),'rtl_files':len(files),'reachable_modules':len(reach),'static_rtl_instance_sites':len(graph),'static_sim_instance_sites':len(simgraph),'testbench_roots':len(tbs),'verification_support_files':len(models),'board_assignments':len(assignments),'board_assignments_sha256':digest,'timing_optimization_profile':profile,'rtl_simulation':'PENDING','quartus':'PENDING'}
    (R/'RESULTADOS').mkdir(exist_ok=True);(R/'RESULTADOS/structure_audit.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2));print('PASS_STRUCTURE')
if __name__=='__main__':main()
