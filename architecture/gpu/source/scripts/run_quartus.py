#!/usr/bin/env python3
"""Compila e analisa o mesmo DB; sem gravacao automatica. Exit !=0 bloqueia SOF."""
from pathlib import Path
from pipeline_fingerprint import fingerprint
import os,sys,shutil,subprocess,re,hashlib,json
ROOT=Path(__file__).resolve().parents[1]
PROJECT='_GPU'
OUT=ROOT/('output_files')
LOG=ROOT/'RESULTADOS'/('PHY_GPU_110MHZ')
LOG.mkdir(parents=True,exist_ok=True)
STATUS=LOG/'STATUS.txt'
SOF=OUT/(PROJECT+'.sof')
PREP=ROOT/'GRAVACAO_FPGA'/('GPU_V517_BENCHMARK_CANDIDATA.sof')
def tool(name):
    for suffix in ('.exe',''):
        p=shutil.which(name+suffix)
        if p:return p
    for home in (os.getenv('QUARTUS_HOME',''),r'C:\intelFPGA_lite\18.1\quartus\bin64',r'C:\intelFPGA\18.1\quartus\bin64'):
        if home:
            for b in (Path(home),Path(home)/'bin64'):
                p=b/(name+'.exe')
                if p.is_file():return str(p)
    raise RuntimeError(name+' ausente; ajuste PATH ou QUARTUS_HOME')
def call(args,log):
    print('[RUN]',*args,flush=True)
    with (LOG/log).open('w',encoding='utf8') as f:
        p=subprocess.run([str(a) for a in args],cwd=ROOT,stdout=f,stderr=subprocess.STDOUT)
    return p.returncode
def status(s):
    STATUS.write_text(s+'\n');print(s,flush=True)
    (ROOT/'RESULTADOS/QUARTUS_STATUS.txt').write_text(('PASS' if s=='PASS_TIMING_MODELO_E_IO' else 'FALHA')+'\n')
def main():
    status('EM_EXECUCAO')
    (LOG/'candidate.json').unlink(missing_ok=True)
    PREP.unlink(missing_ok=True);SOF.unlink(missing_ok=True)
    (OUT/(PROJECT+'.sta.summary')).unlink(missing_ok=True)
    (LOG/(PROJECT+'.sta.summary')).unlink(missing_ok=True)
    # Do not compile a candidate lacking the intended simulation status.
    sim=ROOT/'RESULTADOS'/('SIM_STATUS.txt')
    if not sim.is_file() or sim.read_text().strip()!='PASS':raise RuntimeError('ModelSim gate pendente: '+str(sim))
    profile=json.loads((ROOT/'RESULTADOS'/('sim_profile_'+sim.name+'.json')).read_text())
    if profile.get('architecture')!='V517_BENCHMARK_MODE' or profile.get('raster_lanes')!=16 or profile.get('vendor_texture') is not True or profile['clock_mhz']!=110 or profile.get('gpu_clock_mhz')!=60:
        raise RuntimeError('Perfil ModelSim nao corresponde a V517 / TDP Intel / GPU60 / PHY110 MHz')
    manifest=json.loads((ROOT/'docs/architecture_manifest.json').read_text())
    mode=profile.get('mode')
    if mode=='--benchmark':
        if profile.get('z9_simulation')!='portable_unchanged_z9':raise RuntimeError('Perfil Z9 focado divergente')
        expected=set(manifest['benchmark_testbench_roots'])
    elif mode in ('all','--all-full'):
        if profile.get('z9_simulation')!='vendor':raise RuntimeError('Perfil Z9 integral deve usar IP Intel')
        expected=set(manifest['testbench_roots'])
        if mode=='all':expected.remove('PHY_Boot_Full_TB')
    else:raise RuntimeError('Perfil ModelSim insuficiente')
    if set(profile['selected'])!=expected or len(profile['selected'])!=len(expected):raise RuntimeError('Regressao incompleta ou divergente')
    if profile.get('source_sha256')!=fingerprint():raise RuntimeError('RTL/QSF/dados alterados apos simulacao; repetir regressao')
    for tb in expected:
        if (ROOT/'RESULTADOS'/(tb+'_status.txt')).read_text().strip()!='PASS':raise RuntimeError('TB nao aprovado: '+tb)
    if (ROOT/'RESULTADOS/AUDITORIA_STATUS.txt').read_text().strip()!='PASS':raise RuntimeError('Auditoria pendente')
    qsh=tool('quartus_sh');sta=tool('quartus_sta')
    r=call([qsh,'--flow','compile',PROJECT],'quartus_compile.log')
    for suff in ('fit.rpt','fit.summary','map.rpt','map.summary','sta.rpt','sta.summary','pin','flow.rpt','asm.rpt'):
        p=OUT/(PROJECT+'.'+suff)
        if p.is_file():shutil.copy2(p,LOG/p.name)
    if r or not SOF.is_file():raise RuntimeError('Compile falhou; veja log e reports')
    # Confirm the actual Fitter topology; a successful compile alone is not enough.
    lane16=call([sys.executable,ROOT/'scripts/check_lane16_fit.py',OUT/(PROJECT+'.fit.rpt'),LOG/'lane16_fit.json'],'lane16_fit.log')
    if lane16:raise RuntimeError('Fitter nao confirmou 16 lanes/TDP/Z9/FIFO; veja lane16_fit.log')
    # Both timing checks are executed even if one fails; preserve useful reports.
    ts=LOG/'timing';ts.mkdir(exist_ok=True)
    (ts/'STATUS_TCL.txt').unlink(missing_ok=True)
    s=call([sta,'-t',ROOT/'scripts/run_sta.tcl',PROJECT,ts],'timequest.log')
    pack=call([sys.executable,ROOT/'scripts/check_io_packing.py',OUT/(PROJECT+'.fit.rpt'),LOG/'io_packing.csv'],'io_packing.log')
    summary=(ts/'STATUS_TCL.txt').read_text() if (ts/'STATUS_TCL.txt').is_file() else ''
    if s or pack or not all(re.search(r'(?m)^'+k+r'='+v+r'$',summary) for k,v in [('ROWS','612'),('NEGATIVE','0'),('MISSING','0'),('EXIT','0')]):
        raise RuntimeError('STA externo/interno ou packing nao aprovado. NAO PROGRAMAR SOF em output_files.')
    # Detect a non-applied external constraint as well as no-path gate.
    text=(LOG/'timequest.log').read_text(errors='replace')
    if re.search(r'(?i)reference pin .*invalid|Warning \(332079\)',text):raise RuntimeError('Constraint externa invalida')
    if not re.search(r'(?i)Evaluating HDL-embedded SDC commands',text):
        raise RuntimeError('SDC embutido das DCFIFOs nao confirmado no log')
    counts=re.findall(r'RESET_SYNC_CLEAR_COUNT=(\d+)',text)
    if not counts or max(map(int,counts))<1:
        raise RuntimeError('Nenhum clear de sincronizador encontrado; conferir SDC, sem mascarar outros caminhos')
    if 'VIDEO_CDC_FIRST_STAGE_COUNT=2' not in text:
        raise RuntimeError('CDC: esperados exatamente dois caminhos de primeiro estagio')
    if 'BOOT_SWAP_CDC_FIRST_STAGE_COUNT=2' not in text:
        raise RuntimeError('BOOT/SWAP CDC: esperadas duas novas excecoes especificas')
    if 'PROFILE_SW17_FIRST_STAGE_COUNT=1' not in text or any('PROFILE_SW17_SECOND_STAGE_PASS='+c not in text for c in ('SLOW_85','SLOW_0','FAST_0')):
        raise RuntimeError('CDC SW17 nao certificado nos tres corners')
    if 'BENCH_SW16_FIRST_STAGE_COUNT=1' not in text or any('BENCH_SW16_SECOND_STAGE_PASS='+c not in text for c in ('SLOW_85','SLOW_0','FAST_0')):
        raise RuntimeError('CDC SW16 nao certificado nos tres corners')
    # Check native report as well: all printed setup/hold/recovery/removal/pulse width slacks.
    native=LOG/(PROJECT+'.sta.summary')
    if not native.is_file():raise RuntimeError('Resumo STA nativo ausente')
    slacks=re.findall(r'(?m)^Slack\s*:\s*(-?\d+(?:\.\d+)?)\s*$',native.read_text(errors='replace'))
    if not slacks or any(float(v)<0 for v in slacks):
        raise RuntimeError('STA nativo possui violacoes ou resumo invalido; veja .sta.summary')
    PREP.parent.mkdir(exist_ok=True)
    shutil.copy2(SOF,PREP)
    info={'project':PROJECT,'clock_mhz':110,'phase_requested_ps':8409,'rx_phase_requested_ps':7500,'slow_clock_mhz':60,'sof_sha256':hashlib.sha256(PREP.read_bytes()).hexdigest(),'timing_model':'PCB hypothetical, not board signoff','hardware':'PENDING','architecture':'V517_BENCHMARK_MODE','raster_lanes':16}
    info['asset_sha256']=hashlib.sha256((ROOT/'assets/GPU_ASSETS_FLASH_0x100000.bin').read_bytes()).hexdigest()
    info['benchmark_sha256']=hashlib.sha256((ROOT/'assets/GPU_BENCHMARK_FLASH_0x400000.bin').read_bytes()).hexdigest()
    info['combined_sha256']=hashlib.sha256((ROOT/'assets/GPU_DUAL_ASSETS_FLASH_0x100000.bin').read_bytes()).hexdigest()
    info['source_sha256']=fingerprint()
    (LOG/'candidate.json').write_text(json.dumps(info,indent=2))
    status('PASS_TIMING_MODELO_E_IO')
    print('[SOF CANDIDATA]',PREP,'; hardware ainda pendente')
    (ROOT/'RESULTADOS/TIMING_STATUS.txt').write_text('PASS_MODELO_SSRAM_110MHZ_SETUP_HOLD_IO; hardware pendente\n')
    return 0
if __name__=='__main__':
    try:sys.exit(main())
    except Exception as e:
        print('[BLOQUEADO]',repr(e),flush=True)
        PREP.unlink(missing_ok=True)
        status('FALHA_OU_PENDENTE_NAO_PROGRAMAR')
        (ROOT/'RESULTADOS/TIMING_STATUS.txt').write_text('FALHA_OU_PENDENTE\n')
        sys.exit(2)
