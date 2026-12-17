# -*- coding: utf-8 -*-
"""Executor da suite GPU V5.8.1 / 25 modelos: sem CALL :LABEL do cmd.exe.

Usa diretamente os executáveis ModelSim. Cada testbench exige marcador PASS,
retorno do simulador sem erro e ausência de mensagens de falha.
"""
import os
from pipeline_fingerprint import fingerprint
import json
import queue
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor, wait, FIRST_COMPLETED
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOGS = ROOT / 'RESULTADOS'
WORK = ROOT / 'work_gpu'
LOGS.mkdir(exist_ok=True)
MODE = sys.argv[1] if len(sys.argv)>1 else '--benchmark'
VENDOR_TEXTURE = os.environ.get('GPU_TEXTURE_PORTABLE_SIM','0') != '1'
STATUS_NAME = {'--benchmark':'SIM_STATUS.txt','--pipeline':'SIM_STATUS.txt','--short':'SIM_PHY_SHORT_STATUS.txt','--phy-only':'SIM_PHY_STATUS.txt','--integration':'SIM_PHY_INTEGRATION_STATUS.txt','--framebuffer-only':'SIM_FRAMEBUFFER_ONLY_STATUS.txt','all':'SIM_STATUS.txt','--all-full':'SIM_STATUS.txt','--boot-full-only':'SIM_BOOT_FULL_ONLY_STATUS.txt','--burst-only':'SIM_BURST_ONLY_STATUS.txt','--raster-only':'SIM_RASTER_ONLY_STATUS.txt','--animation-only':'SIM_ANIMATION_ONLY_STATUS.txt','--controls-only':'SIM_CONTROLS_ONLY_STATUS.txt'}[MODE]

CASES = [
    ('Benchmark_Boot_CDC_TB', 'PASS_BENCH_BOOT_CDC both_bases latch reset count_reject readback', 'Benchmark_Boot_CDC_TB_status.txt'),
    ('Benchmark_DMA_Stream_TB', 'PASS_BENCH_DMA_STREAM ten_descriptors textures=40960 faces=25322 boundary wrap limits', 'Benchmark_DMA_Stream_TB_status.txt'),
    ('Benchmark_Scene_TB', 'PASS_BENCH_SCENE faces=15000 rest spin axis wrap10 wrap25', 'Benchmark_Scene_TB_status.txt'),

    ('High_Frequency_TB', 'PASS_HIGH_FREQUENCY clock60 mem110 vga40 split_mul exact_attr reset', 'High_Frequency_TB_status.txt'),
    ('Projection_Fast_TB', 'PASS_PROJECTION_FAST exact_q_r_round flags throughput reset', 'Projection_Fast_TB_status.txt'),
    ('Adaptive_Raster_TB', 'PASS_ADAPTIVE_RASTER exact_groups jump4 early_row stalls clipped', 'Adaptive_Raster_TB_status.txt'),
    ('Memory_Request_CDC_TB', 'PASS_REQUEST_CDC reset_inflight=OK transactions=128', 'Memory_Request_CDC_TB_status.txt'),
    ('Boot_CDC_TB', 'PASS_BOOT_CDC_GPU reset=OK words=128 done_domains=OK', 'Boot_CDC_TB_status.txt'),
    ('PHY_Boot_Short_TB', 'PASS_PHY_SHORT boot_and_patterns', 'PHY_Boot_Short_TB_status.txt'),
    ('PHY_Boot_Full_TB', 'PASS_PHY_FULL boot_768282_words_and_patterns', 'PHY_Boot_Full_TB_status.txt'),
    ('PHY_Framebuffer_TB', 'PASS_PHY_FRAMEBUFFER frames=2 pixels=960000 clear_words=240000', 'PHY_Framebuffer_TB_status.txt'),
    ('PHY_Assets_TB', 'PASS_PHY_ASSETS models=25 faces=90590 textures=102400 words_exact=OK', 'PHY_Assets_TB_status.txt'),
    ('Boot_Engine_Gate_TB', 'PASS_GATE_AND_ARBITER', 'Boot_Engine_Gate_TB_status.txt'),
    ('Model_DMA_Bridge_TB', 'PASS_DMA_BRIDGE_TESTS cases=4 geom_BRAM_writes=0', 'Model_DMA_Bridge_TB_status.txt'),
    ('Framebuffer_Fence_TB', 'PASS_FENCE_AND_SWAP', 'Framebuffer_Fence_TB_status.txt'),
    ('Scene_Z_TB', 'PASS_Z_PARAM_ONLY', 'Scene_Z_TB_status.txt'),
    ('Button_ShortLong_TB', 'PASS_KEY3_SHORT_LONG', 'Button_ShortLong_TB_status.txt'),
    ('Scene_Axis_TB', 'PASS_KEY3_AXIS_SCENE', 'Scene_Axis_TB_status.txt'),
    ('Asset_Address_Map_TB', 'PASS_ASSET_MAP boundary=OK no_framebuffer_alias=OK', 'Asset_Address_Map_TB_status.txt'),
    ('Asset_Bootloader_TB', 'PASS_BOOT_25_MODELS words=768282 boundary=OK checksum=OK', 'Asset_Bootloader_TB_status.txt'),
    ('Model_Read_Arbiter_TB', 'PASS_READ_ARBITER priority=DMA no_overlap response_owner=OK', 'Model_Read_Arbiter_TB_status.txt'),
    ('Geometry_Streaming_TB', 'PASS_STREAM_25_MODELS 90590_faces all_words_exact dma_texture_only', 'Geometry_Streaming_TB_status.txt'),
    ('Geometry_Model_Switch_TB', 'PASS_STREAM_MODEL_SWITCH old_pending=drained new_model=1 faces=2', 'Geometry_Model_Switch_TB_status.txt'),
    ('Scene_Stall_TB', 'PASS_SCENE_STALL starts=6 face_ready_gating=OK', 'Scene_Stall_TB_status.txt'),
    ('Scene_Max_Faces_TB', 'PASS_SCENE_9024 starts=9024 last_face=9023', 'Scene_Max_Faces_TB_status.txt'),
    ('Scene_Model_Selection_TB', 'PASS_KEY2_MODELS modulo=25', 'Scene_Model_Selection_TB_status.txt'),
    ('Model_Light_Fill_TB', 'PASS_LIGHT_FILL signed_dot and selective ambient', 'Model_Light_Fill_TB_status.txt'),
    ('Texture_Cache_TB', 'PASS_TEXTURE_16LANE all_texels reload independent_ports hold', 'Texture_Cache_TB_status.txt'),
    ('Model_Light_Direction_TB', 'PASS_LIGHT_DIRECTIONS 5_geometry_optimized legacy_preserved fallback=OK', 'Model_Light_Direction_TB_status.txt'),
    ('SSRAM_Burst_TB', 'PASS_BURST_CONTROLLER both_modes=OK', 'SSRAM_Burst_TB_status.txt'),
    ('GPU_16Lane_TB', 'PASS_GPU_16LANE physical_frame=OK pixels=325 words=120000', 'GPU_16Lane_TB_status.txt'),
    ('Framebuffer_16Lane_TB', 'PASS_FB16 all_65536_masks clear fence swap stalls reset elastic_buffer', 'Framebuffer_16Lane_TB_status.txt'),
    ('GPU_8Lane_TB', 'PASS_GPU_8LANE physical_frame=OK pixels=325 words=120000', 'GPU_8Lane_TB_status.txt'),
    ('Raster_Pipeline_TB', 'PASS_RASTER_PIPELINE lanes4and8and16 exact_pixels depth stalls fence reset', 'Raster_Pipeline_TB_status.txt'),
    ('Animation_TB', 'PASS_ANIMATION tracks_stream_transform_timer', 'Animation_TB_status.txt'),
    ('Scene_Controls_TB', 'PASS_CONTROLS repeat reverse wrap speed zoom axis frame_commit reset', 'Scene_Controls_TB_status.txt'),
    ('Attribute_Step_Divider_TB', 'PASS_ATTRIBUTE_DIVIDER variable_latency reset_final reset_normalize', 'Attribute_Step_Divider_TB_status.txt'),
    ('Triangle_Scheduler_TB', 'PASS_TRIANGLE_SCHEDULER ordered=48 four_stages attr_overlap stalls invalid reset frame_commit', 'Triangle_Scheduler_TB_status.txt'),
    ('GPU_Triangle_Pipeline_TB', 'PASS_GPU_TRIANGLE_PIPELINE faces=8 words=120000 attr_overlap exact_pixels ordered_z_light_uv', 'GPU_Triangle_Pipeline_TB_status.txt'),
    ('Attribute_Overlap_TB', 'PASS_ATTRIBUTE_OVERLAP faces=16 groups=272 bit_exact next_start invalid reset build15to8 jump', 'Attribute_Overlap_TB_status.txt'),
    ('Geometry_Prefetch_TB', 'PASS_GEOMETRY_PREFETCH window8 queue32 boundary wrap switch dma reset exact_faces', 'Geometry_Prefetch_TB_status.txt'),
    ('Performance_Profiler_TB', 'PASS_PERFORMANCE_PROFILER events lane_ratio mem_window cdc sw17 vblank', 'Performance_Profiler_TB_status.txt'),
]


def validate_asset_rom_depth():
    """Checa tamanho da ROM de cada testbench contra a imagem GPUA atual.

    Protege contra a leitura silenciosamente truncada por $readmemh em testes
    de boot e geometria. Aumentar a BIN exige atualizar o vetor do TB.
    """
    import struct
    bin_path = ROOT / 'assets' / 'GPU_ASSETS_FLASH_0x100000.bin'
    hex_path = ROOT / 'verification' / 'data' / 'GPU_ASSETS_SSRAM_WORDS.hex'
    raw = bin_path.read_bytes()
    if len(raw) < 16 or len(raw) % 4:
        raise RuntimeError('BIN GPUA invalida: tamanho nao multiplo de 4.')
    magic, words = struct.unpack_from('<II', raw)
    if magic != 0x41555047 or words != len(raw) // 4:
        raise RuntimeError('BIN GPUA: cabecalho/tamanho divergentes.')
    with hex_path.open(encoding='ascii') as hex_file:
        hex_lines = sum(1 for line in hex_file if line.strip())
    if hex_lines != words:
        raise RuntimeError('HEX SSRAM contem {} linhas, mas BIN tem {} palavras.'.format(hex_lines, words))

    checked = []
    for tb, _, _ in CASES:
        path = ROOT / 'verification' / 'tb' / (tb + '.v')
        source = path.read_text(encoding='utf-8', errors='replace')
        if 'GPU_ASSETS_SSRAM_WORDS.hex' not in source:
            continue
        match = re.search(r'\breg\s*\[\s*31\s*:\s*0\s*\]\s*rom\s*\[\s*0\s*:\s*(\d+)\s*\]\s*;', source)
        if match is None:
            raise RuntimeError('ROM sem capacidade declarada reconhecivel: {}'.format(tb))
        capacity = int(match.group(1)) + 1
        if capacity != words:
            raise RuntimeError('ROM do {} = {} palavras; BIN = {}. Corrija rom[0:{}].'.format(
                tb, capacity, words, words - 1))
        checked.append(tb)
    if not checked:
        raise RuntimeError('Nenhum testbench com ROM GPUA foi encontrado para conferencia.')
    return words, checked


def validate_testbench_sources():
    """Stop with a useful error if a testbench filename/module/PASS token diverges.

    ModelSim's vlog can compile successfully even when a requested top module
    does not exist; the failure would only happen later during vsim -lib.
    """
    import collections
    names = [name for name, _, _ in CASES]
    for name, n in collections.Counter(names).items():
        if n != 1:
            raise RuntimeError('Testbench duplicado na lista CASES: {}'.format(name))
    for tb, marker, _ in CASES:
        file_path = ROOT / 'verification' / 'tb' / (tb + '.v')
        if not file_path.is_file():
            raise RuntimeError('Arquivo de testbench nao encontrado: {}'.format(file_path))
        source = file_path.read_text(encoding='utf-8', errors='replace')
        if re.search(r'(?m)^\s*module\s+' + re.escape(tb) + r'\b', source) is None:
            declared = re.findall(r'(?m)^\s*module\s+(\w+)', source)
            raise RuntimeError('Modulo de TB incorreto: {} declara {} (esperado {})'.format(
                file_path.name, ', '.join(declared), tb))
        if marker not in source:
            raise RuntimeError('Marcador PASS nao encontrado em {}: {}'.format(file_path.name, marker))
    return len(CASES)


def locate_executables():
    homes = []
    for key in ('MODELSIM_HOME',):
        if os.getenv(key):
            homes.append(Path(os.environ[key].strip('"')))
    homes.extend([
        Path(r'C:\intelFPGA_lite\18.1\modelsim_ase\win32aloem'),
        Path(r'C:\intelFPGA\18.1\modelsim_ase\win32aloem'),
        Path(r'C:\intelFPGA_lite\20.1\modelsim_ase\win32aloem'),
    ])
    from_path = shutil.which('vsim.exe') or shutil.which('vsim')
    if from_path:
        homes.insert(0, Path(from_path).parent)
    for home in homes:
        if home.is_file():
            home = home.parent
        names = {}
        for exe in ('vlib', 'vlog', 'vsim'):
            options = (home / (exe + '.exe'), home / exe)
            names[exe] = next((p for p in options if p.exists()), None)
        if all(names.values()):
            return names
    raise RuntimeError('ModelSim nao encontrado. Configure MODELSIM_HOME para a pasta com vlib.exe, vlog.exe e vsim.exe.')


def run_command(args, log_name, cwd=ROOT):
    result = subprocess.run([str(a) for a in args], cwd=str(cwd), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    content = result.stdout.decode('utf-8', errors='replace')
    (LOGS / log_name).write_text(content, encoding='utf-8')
    return result.returncode, content


def has_error(content):
    return re.search(r'(?im)^\s*#?\s*(?:\*\*\s*(?:Error|Fatal):|FAIL_|Error loading design)',content) is not None


def fail(message, content=''):
    (LOGS / STATUS_NAME).write_text('FALHA\n',encoding='utf-8')
    print('[FALHA]', message, flush=True)
    if content:
        print('--- Ultimas 25 linhas do log ---', flush=True)
        print('\n'.join(content.splitlines()[-25:]), flush=True)
    return 1


# The compiled library is copied, not linked, since vsim may optimize it in place.
# Each worker also has a private cwd (transcript, vsim.wlf, optimization files).
HISTORY = LOGS / 'sim_worker_timings.json'
HEAVY = ['PHY_Boot_Full_TB', 'PHY_Framebuffer_TB', 'PHY_Assets_TB',
         'Asset_Bootloader_TB', 'Geometry_Streaming_TB']


# Memory weights are conservative scheduling heuristics, not measured MB.
# Full SSRAM behavioural models and the map test (observed error 1455)
# must not compete with one another or with ROM-heavy tests at default 14.
MEMORY_HEAVY = frozenset({
    'PHY_Boot_Full_TB', 'PHY_Boot_Short_TB', 'PHY_Framebuffer_TB',
    'PHY_Assets_TB', 'SSRAM_Burst_TB', 'Asset_Address_Map_TB', 'Raster_Pipeline_TB', 'GPU_8Lane_TB', 'GPU_16Lane_TB', 'GPU_Triangle_Pipeline_TB', 'Framebuffer_16Lane_TB',
})
MEMORY_MEDIUM = frozenset({
    'Model_DMA_Bridge_TB', 'Geometry_Model_Switch_TB',
    'Geometry_Streaming_TB', 'Asset_Bootloader_TB', 'Benchmark_DMA_Stream_TB', 'Benchmark_Boot_CDC_TB',
})


def memory_weight(tb, count):
    if tb in MEMORY_HEAVY:
        return count if count <= 6 else count - 3
    if tb in MEMORY_MEDIUM:
        return min(count, 4)
    return 1


def memory_error(log):
    # The exact Windows commit-limit error observed in V550, not arbitrary
    # crashes or functional failures. Do not retry unknown fatal assertions.
    if not re.search(r'(?i)VirtualAlloc\(\) failed', log) or not re.search(
            r'(?i)GetLastError\(\)\s*=\s*1455\b|paging file is too small', log):
        return False
    if re.search(r'(?im)\bFAIL_|\bPASS_', log):
        return False
    for line in log.splitlines():
        if re.search(r'(?i)\*\*\s*(?:Error|Fatal):', line) and not re.search(
                r'(?i)\(vsim-3\).*VirtualAlloc\(\) failed|\(SIGSEGV\) Bad pointer access|vsimk is exiting with code 211', line):
            return False
    return True


def worker_count(selected):
    raw = os.environ.get('MODELSIM_WORKERS', '14')
    try:
        count = int(raw)
    except ValueError:
        raise RuntimeError('MODELSIM_WORKERS precisa ser inteiro positivo.')
    if count < 1:
        raise RuntimeError('MODELSIM_WORKERS precisa ser inteiro positivo.')
    return min(count, len(selected))


def load_history():
    try:
        data = json.loads(HISTORY.read_text(encoding='utf-8'))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def prepare_workers(base, count):
    # Keep relative readmemh paths identical to the original project.
    assets = []
    for directory in ('verification/data',):
        assets.extend(p for p in (ROOT / directory).glob('*')
                      if p.is_file() and p.suffix.lower() in ('.hex', '.mif', '.mem', '.bin'))
    if not (ROOT / 'verification/data/GPU_ASSETS_SSRAM_WORDS.hex').is_file():
        raise RuntimeError('HEX de simulacao ausente.')
    available = queue.Queue()
    for i in range(count):
        cwd = base / ('w{:02d}'.format(i+1))
        cwd.mkdir()
        shutil.copytree(WORK, cwd / 'work_gpu')
        for asset in assets:
            dest = cwd / asset.relative_to(ROOT)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(asset, dest)
        # Respect local simulator settings if generated by the original compile.
        if (ROOT / 'modelsim.ini').is_file():
            shutil.copy2(ROOT / 'modelsim.ini', cwd / 'modelsim.ini')
        available.put(cwd)
    return available


def license_error(log):
    # Only retry infrastructure/license failures, never a functional FAIL marker.
    return (not re.search(r'(?im)^\s*#?\s*FAIL_', log) and
            re.search(r'(?i)(?:unable to (?:checkout|check out|obtain|acquire) (?:a |the )?license|'
                      r'license (?:checkout|check-out|check out) (?:failed|failure)|'
                      r'cannot (?:checkout|check out|obtain|acquire) (?:a |the )?license|'
                      r'licensed number of users already reached|'
                      r'no (?:valid |available )?licenses? (?:available|found)|'
                      r'failed to (?:checkout|check out|obtain|acquire) (?:a |the )?license|'
                      r'flexnet licensing error)', log) is not None)


def execute_case(exe, case, phase, cwd):
    tb, mark, status = case
    log_name = ('elab_' if phase == 'elab' else '') + tb + '.log'
    command = 'quit -f' if phase == 'elab' else 'onerror {quit -code 1}; run -all; quit -f'
    # The stdout file name stays identical to the sequential executor.
    # Unique scratch files also prevent stale waves/transcripts from mixing tests.
    for file in ('transcript', 'vsim.wlf'):
        (cwd / file).unlink(missing_ok=True)
    start = time.perf_counter()
    ret, log = run_command([exe['vsim'], '-c', '-onfinish', 'stop', '-t', '1ps',
                            '-lib', 'work_gpu'] + (['-L','altera_mf_ver'] if VENDOR_TEXTURE else []) + [tb, '-do', command], log_name, cwd)
    duration = time.perf_counter() - start
    ok = not ret and not has_error(log) and (phase == 'elab' or mark in log)
    # A license checkout failure may not use the usual ** Error prefix.
    if license_error(log) or memory_error(log):
        ok = False
    return (case, ok, ret, log, duration)


def phase_run(exe, selected, phase, workers, count, history):
    def priority(case):
        tb = case[0]
        old = history.get(tb, {})
        seconds = old.get(phase + '_seconds', 0) if isinstance(old, dict) else 0
        if isinstance(seconds, (int, float)) and seconds > 0:
            return seconds
        return 1000 - HEAVY.index(tb) if tb in HEAVY else (500 if tb in MEMORY_HEAVY else 0)

    def task(case):
        cwd = workers.get()
        try:
            print('[{}] {}'.format('ELABORANDO' if phase == 'elab' else 'EXECUTANDO', case[0]), flush=True)
            return execute_case(exe, case, phase, cwd)
        finally:
            workers.put(cwd)

    results = []
    pending = sorted(selected, key=priority, reverse=True)
    running = {}
    slots = count
    with ThreadPoolExecutor(max_workers=count) as pool:
        while pending or running:
            # Submit only jobs that fit the remaining memory budget. Do not
            # consume executor threads waiting for a weighted semaphore.
            while pending and len(running) < count:
                pos = next((i for i, c in enumerate(pending)
                            if memory_weight(c[0], count) <= slots), None)
                if pos is None:
                    break
                case = pending.pop(pos)
                weight = memory_weight(case[0], count)
                slots -= weight
                running[pool.submit(task, case)] = weight
            if not running:
                raise RuntimeError('Escalonador sem progresso.')
            done, _ = wait(running, return_when=FIRST_COMPLETED)
            for future in done:
                slots += running.pop(future)
                result = future.result()
                results.append(result)
                case, ok, ret, log, duration = result
                print('[{}] {} {} ({:.1f} s)'.format('OK' if ok else 'ERRO', phase, case[0], duration), flush=True)
    failed = [r for r in results if not r[1]]
    if failed and count > 1 and all(memory_error(r[3]) or license_error(r[3]) for r in failed):
        print('[FALLBACK] Limite de memoria virtual/licenca: repetindo somente os casos recusados, isoladamente.', flush=True)
        # At this point every parallel process has exited. Preserve the
        # initial logs and keep functional failures blocking the suite.
        results = [r for r in results if r[1]]
        for r in failed:
            tb = r[0][0]
            log_name = ('elab_' if phase == 'elab' else '') + tb + '.log'
            prefix = 'parallel_memory_' if memory_error(r[3]) else 'parallel_license_'
            shutil.copy2(LOGS / log_name, LOGS / (prefix + log_name))
            results.append(task(r[0]))
        count = 1
        print('[MODELSIM] Modo sequencial para as etapas restantes desta execucao.', flush=True)
    for case, ok, ret, log, duration in results:
        tb, mark, status = case
        if ok:
            if not isinstance(history.get(tb), dict):
                history[tb] = {}
            history[tb][phase + '_seconds'] = round(duration, 3)
            if phase == 'run':
                (LOGS / status).write_text('PASS\n', encoding='utf-8')
                print('[PASS]', tb, flush=True)
        else:
            (LOGS / status).write_text('FALHA\n', encoding='utf-8')
    failed = [r for r in results if not r[1]]
    if failed:
        case, _, ret, log, _ = failed[0]
        fail('{} {}: exit={}, PASS={}, erro_detectado={} ({} falhas)'.format(
            phase, case[0], ret, case[1] in log, has_error(log), len(failed)), log)
        return False, count
    return True, count


def main():
    (LOGS / STATUS_NAME).write_text('EM_EXECUCAO\n',encoding='utf-8')
    try:
        count = validate_testbench_sources()
        image_words, rom_benches = validate_asset_rom_depth()
        print('[PASS] Preflight: {} fontes, nomes de modulos e marcadores PASS conferidos.'.format(count), flush=True)
        print('[PASS] Preflight: {} ROMs de TB comportam exatamente {} palavras da BIN.'.format(
            len(rom_benches), image_words), flush=True)
    except RuntimeError as err:
        return fail('Preflight ModelSim: {}'.format(err))
    (LOGS / STATUS_NAME).write_text('PENDENTE\n',encoding='utf-8')
    by_name = {c[0]:c for c in CASES}
    def cases(*names): return [by_name[n] for n in names]
    full = by_name['PHY_Boot_Full_TB']
    profiles = {
        '--benchmark':cases(*['Benchmark_Boot_CDC_TB', 'Benchmark_DMA_Stream_TB', 'Benchmark_Scene_TB', 'Model_DMA_Bridge_TB', 'Scene_Controls_TB']),
        '--pipeline':cases(*['High_Frequency_TB', 'Attribute_Step_Divider_TB', 'Attribute_Overlap_TB', 'Projection_Fast_TB', 'Raster_Pipeline_TB', 'Adaptive_Raster_TB', 'GPU_Triangle_Pipeline_TB', 'Framebuffer_Fence_TB', 'Framebuffer_16Lane_TB', 'Memory_Request_CDC_TB', 'Boot_CDC_TB', 'Performance_Profiler_TB', 'Scene_Controls_TB']),
        'all':[c for c in CASES if c != full], '--all-full':CASES,
        '--boot-full-only':[full], '--controls-only':cases('Scene_Controls_TB'),
        '--animation-only':cases('Animation_TB'), '--raster-only':cases('Raster_Pipeline_TB','GPU_8Lane_TB','GPU_16Lane_TB','Framebuffer_16Lane_TB','Texture_Cache_TB'),
        '--burst-only':cases('SSRAM_Burst_TB'), '--short':cases('Memory_Request_CDC_TB','Boot_CDC_TB','PHY_Boot_Short_TB','SSRAM_Burst_TB'),
        '--phy-only':cases('Memory_Request_CDC_TB','Boot_CDC_TB','PHY_Boot_Short_TB','PHY_Framebuffer_TB','PHY_Assets_TB','SSRAM_Burst_TB'),
        '--integration':cases('Boot_CDC_TB','PHY_Framebuffer_TB','PHY_Assets_TB','SSRAM_Burst_TB'),
        '--framebuffer-only':cases('PHY_Framebuffer_TB')}
    selected = profiles[MODE]
    if MODE=='all':
        (LOGS / full[2]).write_text('SKIPPED_OPTIONAL\n',encoding='utf-8')
        (LOGS / (full[0]+'.log')).unlink(missing_ok=True)
        print('[SKIP] PHY_Boot_Full_TB: opcional, use 12_VALIDAR_BOOT_INTEGRAL.bat',flush=True)
    (LOGS / ('sim_profile_'+STATUS_NAME+'.json')).write_text(json.dumps({'clock_mhz':110,'gpu_clock_mhz':60,'architecture':'V517_BENCHMARK_MODE','raster_lanes':16,'vendor_texture':VENDOR_TEXTURE,'z9_simulation':'portable_unchanged_z9' if MODE in ('--pipeline','--benchmark') else ('vendor' if VENDOR_TEXTURE else 'portable'),'source_sha256':fingerprint(),'mode':MODE,'selected':[c[0] for c in selected],'not_selected':[c[0] for c in CASES if c not in selected]},indent=2)+'\n',encoding='utf-8')
    for _,_,status in selected:
        (LOGS / status).unlink(missing_ok=True)
    try:
        exe = locate_executables()
    except RuntimeError as err:
        return fail(str(err))
    print('[MODELSIM] Texture: '+('Intel altera_mf_ver TDP' if VENDOR_TEXTURE else 'portable debug; Quartus gate blocked'),flush=True)
    print('[MODELSIM] Binarios:',exe['vsim'].parent,flush=True)
    if WORK.exists():
        try:
            shutil.rmtree(WORK)
        except OSError as e:
            return fail('Nao foi possivel limpar work_gpu: {}'.format(e))
    ret,log=run_command([exe['vlib'],'work_gpu'],'vlib.log')
    if ret or has_error(log):
        return fail('vlib falhou (exit={})'.format(ret),log)
    sources=['-sv','-work','work_gpu'] + (['+define+GPU_TEXTURE_TDP_SIM'] if VENDOR_TEXTURE else []) + (['+define+GPU_Z9_FAST_SIM'] if MODE in ('--pipeline','--benchmark') else []) + ['-f','verification/rtl.f'] + [
        'verification/tb/{}.v'.format(tb) for tb,_,_ in selected
    ]
    ret,log=run_command([exe['vlog']] + sources,'sim_compile.log')
    if ret or has_error(log) or not re.search(r'Errors:\s*0\s*,\s*Warnings:\s*0',log):
        return fail('vlog falhou ou apresentou erros/avisos (exit={})'.format(ret),log)
    print('[PASS] Compilacao RTL + {} testbenches'.format(len(selected)),flush=True)
    count = worker_count(selected)
    history = load_history()
    started = time.perf_counter()
    print('[MODELSIM] {} workers (limite MODELSIM_WORKERS; padrao 14).'.format(count), flush=True)
    print('[MODELSIM] Escalonamento ponderado: pesado={} medio={} leve=1 (orcamento={}).'.format(memory_weight('PHY_Assets_TB', count), memory_weight('Asset_Bootloader_TB', count), count), flush=True)
    # Random private root avoids collisions with stale scratch dirs from other runs.
    # The outer executor itself must not be launched twice for the same project.
    with tempfile.TemporaryDirectory(prefix='sim_workers_', dir=ROOT) as temp:
        workers = prepare_workers(Path(temp), count)
        # Preserve original barrier: all elaborations must pass before any run.
        ok, count = phase_run(exe, selected, 'elab', workers, count, history)
        if not ok:
            return 1
        print('[PASS] Elaboracao antecipada de {} testbenches'.format(len(selected)), flush=True)
        ok, count = phase_run(exe, selected, 'run', workers, count, history)
        HISTORY.write_text(json.dumps(history, indent=2, sort_keys=True) + '\n', encoding='utf-8')
        if not ok:
            return 1
    print('[TEMPO] Elaboracao + simulacao: {:.1f} s'.format(time.perf_counter()-started), flush=True)
    (LOGS / STATUS_NAME).write_text('PASS\n',encoding='utf-8')
    print('[PASS] {} testbenches do ModelSim aprovados.'.format(len(selected)),flush=True)
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except Exception as exc:
        sys.exit(fail('Excecao no executor: {}'.format(exc)))
