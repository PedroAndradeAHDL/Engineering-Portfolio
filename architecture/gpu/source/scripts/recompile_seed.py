#!/usr/bin/env python3
"""Recompile V517 RTL with a different Fitter placement seed, preserving regression evidence."""
from pathlib import Path
import datetime, hashlib, json, re, shutil, subprocess, sys, zipfile
ROOT=Path(__file__).resolve().parents[1]
from pipeline_fingerprint import fingerprint
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def check(root, expected):
    bad=[f for f,h in expected.items() if not (root/f).is_file() or digest(root/f)!=h]
    if bad: raise RuntimeError('Arquivos divergentes: '+', '.join(bad))
def seed_qsf(raw,seed):
    pat=rb'(?im)^[ \t]*set_global_assignment[ \t]+-name[ \t]+SEED\b[^\r\n]*(?:\r?\n|$)'
    matches=re.findall(pat,raw)
    if len(matches)>1 or any(not re.fullmatch(rb'[ \t]*set_global_assignment[ \t]+-name[ \t]+SEED[ \t]+[1-9][0-9]*[ \t]*(?:\r?\n)?',m,re.I) for m in matches):
        raise RuntimeError('SEED QSF inesperada; nenhum arquivo alterado')
    raw=re.sub(pat,b'',raw)
    nl=b'\r\n' if b'\r\n' in raw else b'\n'
    if not raw.endswith(b'\n'):raw+=nl
    return raw+b'set_global_assignment -name SEED '+str(seed).encode()+nl

def pack():
    target=ROOT/'RESULTADOS_GPU_V517_GPU60.zip'
    tmp=target.with_suffix('.tmp')
    with zipfile.ZipFile(tmp,'w',compression=zipfile.ZIP_DEFLATED) as z:
        for p in sorted((ROOT/'RESULTADOS').rglob('*')):
            if p.is_file():z.write(p,p.relative_to(ROOT/'RESULTADOS').as_posix())
    tmp.replace(target)
    print('[OK]',target,flush=True)
def run(seed):
    if not 1<=seed<=2147483647:raise ValueError('Seed deve ser inteiro positivo')
    profile=json.loads((ROOT/'RESULTADOS/sim_profile_SIM_STATUS.txt.json').read_text())
    if profile.get('source_sha256')!=fingerprint() or (ROOT/'RESULTADOS/SIM_STATUS.txt').read_text().strip()!='PASS':raise RuntimeError('Regressao V517 ausente ou fontes alteradas')
    qsf=ROOT/'_GPU.qsf'; raw=qsf.read_bytes(); new=seed_qsf(raw,seed)
    backup=ROOT.parent/(ROOT.name+'_BACKUP_V517_SEED_'+str(seed)+'_'+datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f'))
    backup.mkdir();shutil.copy2(qsf,backup/'_GPU.qsf')
    try:
        qsf.write_bytes(new)
        # The original board fingerprint remains mandatory, excluding only SEED.
        subprocess.run([sys.executable,str(ROOT/'scripts/audit_structure.py')],cwd=ROOT,check=True)
    except BaseException:
        qsf.write_bytes(raw);raise
    # Preserve all ModelSim logs; archive only old physical results and programming outputs.
    for rel in ('output_files','GRAVACAO_FPGA','RESULTADOS/PHY_GPU_110MHZ','RESULTADOS_GPU_V517_GPU60.zip'):
        p=ROOT/rel
        if p.exists():
            dst=backup/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.move(str(p),str(dst))
    (ROOT/'output_files').mkdir(exist_ok=True);(ROOT/'GRAVACAO_FPGA').mkdir(exist_ok=True)
    for n in ('QUARTUS_STATUS.txt','TIMING_STATUS.txt'):(ROOT/'RESULTADOS'/n).write_text('PENDENTE\n')
    (ROOT/'RESULTADOS/v517_seed.json').write_text(json.dumps({'seed':seed,'rtl':'V517 fingerprint identical','sim':'V517 regression reused (gate checked)','backup':str(backup)},indent=2)+'\n')
    print('[RUN] Fitter seed',seed,'; ModelSim preservado; backup:',backup,flush=True)
    try:
        rc=subprocess.run([sys.executable,str(ROOT/'scripts/run_quartus.py')],cwd=ROOT).returncode
        if rc==0:
            rc=subprocess.run([sys.executable,str(ROOT/'scripts/prepare_programming.py')],cwd=ROOT).returncode
        if rc:print('[BLOQUEADO] Nao programe. Confira os reports. Nenhuma excecao STA removida.',flush=True)
        return rc
    finally:pack()
if __name__=='__main__':
    try:sys.exit(run(int(sys.argv[1]) if len(sys.argv)>1 else 2))
    except Exception as e:print('[FALHA]',e,flush=True);sys.exit(2)
