"""Local, restartable batch rendering. No network, no files uploaded."""
import argparse, collections, hashlib, json, re, sys, unicodedata, zipfile, os, tempfile
from pathlib import Path
from datetime import datetime
from urllib.parse import urlsplit
from exportar_completo import export
from processar import ROOT

def atomic_json(path, value):
    fd,name=tempfile.mkstemp(prefix='.cv-',suffix='.tmp',dir=path.parent)
    try:
        with os.fdopen(fd,'w',encoding='utf-8') as f:json.dump(value,f,ensure_ascii=False,indent=2)
        os.replace(name,path)
    finally:
        if os.path.exists(name):os.unlink(name)

def slug(s, maxlen=64):
    s=unicodedata.normalize('NFKC',str(s));s=re.sub(r'[^\w .-]+','_',s).strip(' ._')[:maxlen].rstrip(' .') or 'Sem_nome'
    if re.match(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)',s,re.I):s='_'+s
    return s

def identity(url):
    u=urlsplit(url);m=re.fullmatch(r'/(?:g/[^/]+/)?c/([A-Za-z0-9_-]+)/?',u.path)
    if u.scheme!='https' or u.netloc not in ('chatgpt.com','chat.openai.com') or not m:raise ValueError('Origem de conversa invalida')
    return m.group(1)

def route_project(url):
    # Route slug is a hint, not an authoritative display name. Keep ID prefix to distinguish projects.
    u=urlsplit(url);identity(url)
    m=re.fullmatch(r'/g/g-p-([0-9a-fA-F]{32})(?:-([A-Za-z0-9-]+))?/c/[A-Za-z0-9_-]+/?',u.path)
    if not m:return 'Sem_projeto'
    return (m.group(2) or 'Projeto')[:10].strip('-')+'_'+m.group(1)[:8].lower()

def inspect(path):
    if path.stat().st_size>2*1024**3:raise ValueError('Captura acima de 2 GiB')
    data=json.loads(path.read_text(encoding='utf-8-sig'))
    if data.get('schema')!='chatvault.capture':raise ValueError('Selecione JSON bruto da extensao')
    src=data['source'];cid=identity(src['url']);title=str(src.get('title') or cid);batch=data.get('batch') or {};project=str(batch.get('project') or '').strip() or route_project(src['url'])
    # Include observed content, media and evidence; ignore outer capture timestamp.
    payload={k:data.get(k) for k in ('messages','edges','assets','boundaries','stopped','errors','collisions','trace','diagnostic')}
    payload['anchor_method']=batch.get('anchor_method','manual_legacy');payload['version']=data.get('version')
    digest=hashlib.sha256(json.dumps(payload,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest()
    return cid,title,project,digest,len(data.get('messages',[]))

def output_exists(root,entry):
    try:
        from integridade import safe_path,check_manifest
        p=safe_path(root,entry['output'].replace('\\','/'));issues=check_manifest(p)
        if issues or (issues is None and entry.get('manifest_required')):return False
        return all((p/n).is_file() and (p/n).stat().st_size>0 for n in ('Conversa.pdf','Conversa.html','Conversa.md','auditoria_renderizacao.json'))
    except (KeyError,ValueError,OSError):return False

def _run_batch(paths,root,renderer=export):
    root=root.resolve();root.mkdir(parents=True,exist_ok=True);catalog=root/'catalogo_conversas.json'
    from integridade import safe_path
    safe_path(root,catalog.name)
    db=json.loads(catalog.read_text(encoding='utf-8')) if catalog.exists() else {'version':1,'entries':{}}
    if db.get('version')!=1 or not isinstance(db.get('entries'),dict):raise ValueError('Catalogo invalido; preserve o arquivo e revise.')
    stats=collections.Counter();details=[]
    for i,path in enumerate(paths,1):
        path=Path(path).resolve();print(f'[{i}/{len(paths)}] {path.name}',flush=True);entry=None
        try:
            cid,title,project,digest,count=inspect(path);key=cid+':'+digest;entry=db['entries'].get(key)
            if entry and entry.get('state') in ('exported','warnings') and output_exists(root,entry):stats['skipped']+=1;details.append({'state':'skipped'});continue
            if not entry:entry={'conversation_id':cid,'title':title,'project':project,'fingerprint':digest,'attempts':0};db['entries'][key]=entry
            entry.update(state='running',attempts=entry['attempts']+1,source=str(path));atomic_json(catalog,db)
            folder=safe_path(root,slug(project,20)+'/'+slug(title,20)+'_'+hashlib.sha256(cid.encode()).hexdigest()[:10]);folder.mkdir(parents=True,exist_ok=True)
            c,out,_=renderer(path,folder)
            proc=json.loads((out.parent/'diagnostico_compartilhavel.json').read_text(encoding='utf-8'))
            method=proc.get('batch_anchor_method','human');verified=proc.get('sequence_status')=='OBSERVED_CHAIN_VERIFIED'
            warnings=(c.get('status')!='RENDERED_NOT_CERTIFIED' or proc.get('status')=='DIAGNOSTIC_WITH_WARNINGS' or not verified or method!='human')
            state='warnings' if warnings else 'exported';entry.update(state=state,output=str(out.resolve().relative_to(root)),messages=count,anchor_method=method,manifest_required=(out/'MANIFEST_EXPORTACAO_SHA256.json').is_file());stats[state]+=1
            details.append({'state':state,'messages':count,'pages':c.get('pdf_pages',c.get('pages',0)),'sequence_verified':verified,'anchor_method':method if method in ('human','experimental') else 'unknown'})
        except Exception as e:
            print('Falha nesta captura:',type(e).__name__,str(e),flush=True);stats['failed']+=1;details.append({'state':'failed','error_type':type(e).__name__ if type(e).__name__ in ('ValueError','OSError','FileNotFoundError','JSONDecodeError','RuntimeError','KeyError','TypeError') else 'Other'})
            if entry is not None:entry['state']='failed'
        finally:atomic_json(catalog,db)
    report={'batch_version':'0.7.0','selected':len(paths),'counts':dict(stats),'jobs':details,'completeness_proven':False};stamp=datetime.now().strftime('%Y%m%d_%H%M%S_%f');p=root/('RELATORIO_LOTE_'+stamp+'.json');atomic_json(p,report)
    z=root/('RESULTADOS_LOTE_V07_'+stamp+'.zip')
    with zipfile.ZipFile(z,'w',zipfile.ZIP_DEFLATED) as f:f.write(p,'relatorio_lote.json')
    return report,z

def run_batch(paths,root,renderer=export):
    root=root.resolve();root.mkdir(parents=True,exist_ok=True);lock=root/'.chatvault.lock'
    try:fd=os.open(lock,os.O_CREAT|os.O_EXCL|os.O_WRONLY)
    except FileExistsError:raise RuntimeError('Biblioteca ocupada. Se houve encerramento abrupto, confirme que nao ha outro ChatVault e remova .chatvault.lock manualmente.')
    try:
        os.close(fd);return _run_batch(paths,root,renderer)
    finally:lock.unlink(missing_ok=True)

def main():
    p=argparse.ArgumentParser();p.add_argument('captures',nargs='*');p.add_argument('--library',type=Path,default=Path.home()/'CHATVAULT_LIBRARY');a=p.parse_args();paths=a.captures
    if not paths:
        try:
            import tkinter as tk
            from tkinter import filedialog
            r=tk.Tk();r.withdraw();r.attributes('-topmost',True);paths=list(filedialog.askopenfilenames(title='Selecione uma ou varias capturas JSON (Ctrl/Shift)',filetypes=[('Capturas JSON','*.json')]));r.destroy()
        except Exception:paths=[x.strip(' "') for x in input('Caminhos JSON separados por ;: ').split(';') if x.strip()]
    if not paths:return 2
    print('Execute somente uma instancia do processador de lote por biblioteca.',flush=True)
    report,z=run_batch(paths,a.library);print(json.dumps(report,ensure_ascii=False,indent=2));print('ZIP DE METRICAS (revise antes de compartilhar):',z);return 1 if report['counts'].get('failed') else 0
if __name__=='__main__':sys.exit(main())
