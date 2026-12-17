#!/usr/bin/env python3
"""Prepare matching V517 SOF + two catalog BINs only after all gates pass."""
from pathlib import Path
import hashlib,json,shutil,sys
from pipeline_fingerprint import fingerprint
P=Path(__file__).resolve().parents[1]; A=P/'assets'; G=P/'GRAVACAO_FPGA'; L=P/'RESULTADOS'; SOF=P/'output_files/_GPU.sof'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def run():
 for n in ('AUDITORIA_STATUS.txt','SIM_STATUS.txt','QUARTUS_STATUS.txt'):
  assert (L/n).read_text().strip()=='PASS',n+' required'
 assert (L/'TIMING_STATUS.txt').read_text().strip().startswith('PASS_MODELO_SSRAM_110MHZ_SETUP_HOLD_IO')
 c=json.loads((L/'PHY_GPU_110MHZ/candidate.json').read_text());m=json.loads((A/'manifesto_benchmark.json').read_text());profile=json.loads((L/'sim_profile_SIM_STATUS.txt.json').read_text())
 assert c['architecture']=='V517_BENCHMARK_MODE' and c['clock_mhz']==110 and c['slow_clock_mhz']==60 and c['raster_lanes']==16
 assert SOF.exists() and SOF.stat().st_size>100000 and c['sof_sha256']==sha(SOF)
 assert c['source_sha256']==profile['source_sha256']==fingerprint()
 assert profile['mode'] in ('--benchmark','all','--all-full')
 paths={'GPU_ASSETS_FLASH_0x100000.bin':('asset_sha256','original_sha256'),'GPU_BENCHMARK_FLASH_0x400000.bin':('benchmark_sha256','sha256'),'GPU_DUAL_ASSETS_FLASH_0x100000.bin':('combined_sha256','combined_sha256')}
 for file,(key1,key2) in paths.items():assert sha(A/file)==c[key1]==m[key2],file+' mismatch'
 G.mkdir(exist_ok=True);name='GPU_V517_BENCHMARK_CANDIDATA.sof';shutil.copyfile(SOF,G/name)
 for file in paths:shutil.copyfile(A/file,G/file)
 text=f'''DE2i-150 | GPU V5.17.0 | CANDIDATA A VALIDACAO FISICA
SOF: {name} | SHA256 {c['sof_sha256']}
NAO use a SOF V516 como candidata V517. Preserve a V516 aprovada para rollback.
Programacao manual Flash NOR de assets (Terasic Control Panel, modo x16), NAO EPCS64.
Opcao A (recomendada se a ferramenta apaga toda a Flash de assets):
  GPU_DUAL_ASSETS_FLASH_0x100000.bin
  Address (hex x16): {m['combined_flash_address_x16']}
  Length (hex x16):  {m['combined_flash_length_x16']}
  {m['combined_bytes']} bytes; SHA256 {m['combined_sha256']}
  Contem BIN original, padding FF, BIN benchmark. Nenhum byte antes de 0x100000 no arquivo.
Opcao B (somente se confirmada a gravacao/apagamento por setores, sem apagar o catalogo anterior):
  GPU_BENCHMARK_FLASH_0x400000.bin
  Address (hex x16): {m['flash_address_x16']}
  Length (hex x16):  {m['flash_length_x16']}
  {m['bytes']} bytes; SHA256 {m['sha256']}
  Use apenas se BIN original ja estiver instalada e conferida.
ATENCAO: faca backup do conteudo Flash que deseja preservar, inclusive area reservada anterior a 0x100000.
Confirme comportamento de apagamento do Control Panel e releia ambas as regioes apos gravacao.
Nao grave a BIN combinada no endereco 0; os enderecos acima sao em palavras x16, nao bytes.
Depois programe a SOF V517 por JTAG. SW16=0: apresentacao; SW16=1: benchmark.
Posicione SW16 ANTES de soltar reset (KEY3 longo); alteracoes durante a execucao sao ignoradas.
SW17 continua HUD expandido. KEY2 navega, SW0 inverte, SW1 seleciona zoom/velocidade, KEY3 curto alterna X/Y.
Teste apresentacao, benchmark, troca de volta, modo latched, 10 modelos, rotação e repouso.
Nenhum BAT programa automaticamente a placa.
'''
 (G/'INSTRUCOES_GRAVACAO.txt').write_text(text,encoding='utf8');print(text);print('PASS_PREPARAR_V517')
if __name__=='__main__':
 try:run()
 except Exception as e:
  print('FAIL_PREPARAR',repr(e));sys.exit(1)
