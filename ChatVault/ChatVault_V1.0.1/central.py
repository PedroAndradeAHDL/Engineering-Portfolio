"""Central menu backend. All private outputs stay local."""
import json, os, sys, subprocess, tempfile
from pathlib import Path
from datetime import datetime
ROOT=Path(__file__).resolve().parent
CONFIG=Path.home()/'.chatvault_config.json'

def load_library():
    if CONFIG.exists():
        d=json.loads(CONFIG.read_text(encoding='utf-8'))
        return Path(d['library']).expanduser().resolve()
    return Path.home()/'CHATVAULT_LIBRARY'

def choose(kind,title):
    try:
        import tkinter as tk
        from tkinter import filedialog
        root=tk.Tk();root.withdraw();root.attributes('-topmost',True)
        try:
            if kind=='directory':return filedialog.askdirectory(title=title)
            if kind=='multi':return list(filedialog.askopenfilenames(title=title,filetypes=[('JSON','*.json')]))
            return filedialog.askopenfilename(title=title,filetypes=[('JSON','*.json')])
        finally:root.destroy()
    except Exception:
        s=input(title+': ').strip().strip('"')
        return [x.strip(' "') for x in s.split(';') if x.strip()] if kind=='multi' else s

def diagnostics():
    from integridade import check_records,compare
    print('1 - Verificar pacote e permissoes\n2 - Testes automatizados Python\n3 - Comparar dois JSONs locais\n4 - Testes JavaScript (Node opcional)')
    c=input('Opcao: ').strip()
    if c=='1':
        from security_check import review
        d=json.loads((ROOT/'MANIFEST_SHA256.json').read_text(encoding='utf-8'));issues=check_records(ROOT,d['files']);r=review(ROOT)
        print(json.dumps({'package_issues':issues,'permissions':r},ensure_ascii=False,indent=2));return int(bool(issues or r['issues']))
    if c=='2':return subprocess.call([sys.executable,'-m','unittest','discover','-s','tests','-p','test_[!b]*.py','-v'],cwd=ROOT)
    if c=='3':
        a=choose('one','Primeira captura');b=choose('one','Segunda captura')
        if a and b:print(json.dumps(compare(Path(a),Path(b)),indent=2))
        return 0
    if c=='4':
        import shutil
        if not shutil.which('node'):print('Node.js nao instalado. Teste opcional.');return 1
        return subprocess.call(['node','--test',*[str(x) for x in sorted((ROOT/'tests').glob('*.cjs'))]],cwd=ROOT)
    return 0

def main(action):
    lib=load_library()
    if action=='config':
        print('Biblioteca atual:',lib);folder=choose('directory','Escolha a pasta da biblioteca')
        if folder:
            dest=Path(folder).resolve();dest.mkdir(parents=True,exist_ok=True)
            fd,n=tempfile.mkstemp(dir=CONFIG.parent,prefix='.cv-config-')
            try:
                with os.fdopen(fd,'w',encoding='utf-8') as f:json.dump({'library':str(dest)},f,ensure_ascii=False)
                os.replace(n,CONFIG)
            finally:
                if os.path.exists(n):os.unlink(n)
            print('Configuracao salva. Arquivos antigos nao foram movidos.')
        return 0
    if action=='library':
        lib.mkdir(parents=True,exist_ok=True);print(lib)
        if os.name=='nt':os.startfile(str(lib))
        return 0
    if action=='diagnostics':return diagnostics()
    if action=='audit':
        from integridade import audit_library,audit_export
        print('Enter para biblioteca atual; A para escolher uma pasta.')
        folder=choose('directory','Selecione a pasta de exportacao ou biblioteca') if input().strip().lower()=='a' else str(lib)
        if not folder:return 0
        p=Path(folder).resolve()
        if not p.is_dir():print('Pasta inexistente.');return 1
        r=audit_export(p) if (p/'Conversa.pdf').exists() else audit_library(p);print(json.dumps(r,ensure_ascii=False,indent=2))
        target=p/('AUDITORIA_LOCAL_'+datetime.now().strftime('%Y%m%d_%H%M%S_%f')+'.json')
        # Library audit reports must not alter sealed export folders.
        if (p/'Conversa.pdf').exists():target=p.parent/target.name
        with target.open('x',encoding='utf-8') as f:json.dump(r,f,ensure_ascii=False,indent=2)
        print('Relatorio:',target);return int(bool(r.get('failed') or r.get('catalog_issues') or r.get('status')=='FAIL'))
    if action in ('single','batch'):
        from exportar_lote import run_batch
        print('Primeiro capture no Chrome e salve os JSONs. Use apenas conversas autorizadas.')
        paths=choose('one' if action=='single' else 'multi','Selecione captura(s) bruta(s) JSON')
        if not paths:return 0
        if isinstance(paths,str):paths=[paths]
        r,z=run_batch(paths,lib);print(json.dumps(r,ensure_ascii=False,indent=2));print('Biblioteca:',lib,'\nZIP de metricas (revise antes de enviar):',z);return int(bool(r['counts'].get('failed')))
    return 1
if __name__=='__main__':
    try:sys.exit(main(sys.argv[1]))
    except Exception as e:print('FALHA:',type(e).__name__,str(e));sys.exit(1)
