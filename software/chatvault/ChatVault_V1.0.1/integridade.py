"""Local integrity checks. Hash manifests detect changes, not authenticity or source completeness."""
import argparse, hashlib, json, re, sys
from pathlib import Path, PurePosixPath
from urllib.parse import urlsplit

MANIFEST='MANIFEST_EXPORTACAO_SHA256.json'

def digest(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
    return h.hexdigest()

def safe_path(root,name):
    if not isinstance(name,str) or '\\' in name or ':' in name or any(x in ('','.','..') for x in name.split('/')):raise ValueError('Caminho inseguro')
    rel=PurePosixPath(name)
    if rel.is_absolute():raise ValueError('Caminho absoluto')
    root=root.resolve();p=root
    for part in rel.parts:
        p=p/part
        if p.is_symlink() or (hasattr(p,'is_junction') and p.is_junction()):raise ValueError('Link ou junction nao permitido')
    if not p.resolve().is_relative_to(root):raise ValueError('Caminho fora da raiz')
    return p

def records(root,paths):
    return {p.relative_to(root).as_posix():{'bytes':p.stat().st_size,'sha256':digest(p)} for p in sorted(set(paths)) if p.is_file() and not p.is_symlink()}

def seal_export(out,source):
    out=out.resolve();root=out.parent;source=source.resolve()
    paths=[p for p in out.rglob('*') if p.is_file() and p.name!=MANIFEST]
    if source.parent==root and source.name=='conversa_local.json':
        paths.append(source)
        paths.extend(p for p in (root/'imagens').glob('*') if p.is_file())
    for p in paths:safe_path(root,p.relative_to(root).as_posix())
    value={'schema':'chatvault.export.integrity.v1','output':out.name,'files':records(root,paths),'completeness_proven':False}
    (out/MANIFEST).write_text(json.dumps(value,indent=2),encoding='utf-8')
    return value

def check_records(root,entries):
    problems=[]
    if not isinstance(entries,dict) or not entries:return ['manifest_empty']
    for name,r in entries.items():
        try:
            p=safe_path(root,name)
            if not isinstance(r,dict) or not re.fullmatch('[0-9a-f]{64}',r.get('sha256','')):raise ValueError()
            if not p.is_file():problems.append('missing_file')
            elif p.stat().st_size!=r.get('bytes') or digest(p)!=r['sha256']:problems.append('hash_mismatch')
        except (ValueError,OSError,TypeError):problems.append('unsafe_path_or_record')
    return problems

def check_manifest(out):
    out=out.resolve();m=out/MANIFEST
    if not m.is_file():return None
    try:
        if m.is_symlink():return ['unsafe_manifest']
        d=json.loads(m.read_text(encoding='utf-8'));entries=d['files']
        if d.get('schema')!='chatvault.export.integrity.v1' or d.get('output')!=out.name:return ['manifest_invalid']
        issues=check_records(out.parent,entries)
        required={out.name+'/'+n for n in ('Conversa.pdf','Conversa.html','Conversa.md','auditoria_renderizacao.json')}
        actual={p.relative_to(out.parent).as_posix() for p in out.rglob('*') if p.is_file() and p.name!=MANIFEST}
        if not required.issubset(entries) or not actual.issubset(entries):issues.append('unlisted_output')
        return issues
    except (ValueError,TypeError,KeyError,OSError):return ['manifest_invalid']

def audit_export(out):
    from bs4 import BeautifulSoup
    import pymupdf
    out=out.resolve();issues=[];warnings=[];stats={}
    hashes=check_manifest(out)
    if hashes is None:warnings.append('legacy_without_manifest')
    else:issues.extend(hashes)
    try:
        s=BeautifulSoup(safe_path(out,'Conversa.html').read_text(encoding='utf-8'),'html.parser')
        sections=s.select('section.message');ids=[t.get('id') for t in sections];stats['html_messages']=len(ids)
        if ids!=['m'+str(i) for i in range(1,len(ids)+1)]:issues.append('html_message_ids')
        if s.find(['script','iframe','object','embed','form','base','foreignobject','link']):issues.append('active_html')
        for t in s.find_all(True):
            if any(k.lower().startswith('on') for k in t.attrs):issues.append('event_attribute');break
            if t.has_attr('src') and (t.name!='img' or not str(t['src']).startswith('data:image/')):issues.append('external_resource');break
        for t in s.find_all('a',href=True):
            h=t['href'];u=urlsplit(h)
            if not (re.fullmatch(r'#m\d+',h) or (u.scheme in ('http','https') and u.hostname and not u.username and not u.password)):issues.append('unsafe_link');break
        csp=s.find('meta',attrs={'http-equiv':'Content-Security-Policy'})
        if not csp or "default-src 'none'" not in csp.get('content','') or "img-src data:" not in csp.get('content',''):issues.append('missing_csp')
        md=safe_path(out,'Conversa.md').read_text(encoding='utf-8');media_refs=re.findall(r'!\[[^\n]*?\]\(midia/([0-9a-f]{64}\.[a-z0-9]+)\)',md);stats['markdown_media_references']=len(media_refs)
        for name in set(media_refs):
            p=safe_path(out,'midia/'+name)
            if not p.is_file() or digest(p)!=name.split('.')[0]:issues.append('markdown_media_invalid')
        for p in (out/'midia').glob('*'):
            if p.is_file() and (not re.fullmatch(r'[0-9a-f]{64}\.[a-z0-9]+',p.name) or digest(safe_path(out,'midia/'+p.name))!=p.stem):issues.append('markdown_media_invalid')
        with pymupdf.open(safe_path(out,'Conversa.pdf')) as doc:
            stats['pdf_pages']=len(doc);stats['pdf_bookmarks']=len(doc.get_toc());stats['pdf_internal_links']=0
            if doc.embfile_count():issues.append('embedded_file')
            if stats['pdf_bookmarks']!=len(ids):issues.append('bookmark_count')
            for p in doc:
                for link in p.get_links():
                    k=link.get('kind')
                    if k in (pymupdf.LINK_GOTO,pymupdf.LINK_NAMED):stats['pdf_internal_links']+=1
                    elif k!=pymupdf.LINK_URI or urlsplit(link.get('uri','')).scheme not in ('http','https'):issues.append('unsafe_pdf_link')
            if stats['pdf_internal_links']<len(ids):issues.append('internal_link_count')
            for x in range(1,doc.xref_length()):
                if doc.xref_is_stream(x):continue
                if re.search(r'/S\s*/(?:JavaScript|Launch|SubmitForm|ImportData)\b|/JS\s|/EmbeddedFiles\s',doc.xref_object(x)):issues.append('active_pdf_action');break
        source=out.parent/'conversa_local.json'
        if source.is_file():
            data=json.loads(safe_path(out.parent,'conversa_local.json').read_text(encoding='utf-8'));msgs=data['messages'];stats['json_messages']=len(msgs)
            if msgs and not {'user','assistant'}.issubset({m.get('role') for m in msgs}):warnings.append('missing_interlocutor')
            if len(msgs)!=len(ids):warnings.append('json_html_count_difference')
            expected=['user' if m.get('role')=='user' else 'assistant' for m in msgs]
            observed=['user' if 'user' in t.get('class',[]) else 'assistant' for t in sections]
            if len(expected)==len(observed) and expected!=observed:issues.append('role_order_mismatch')
            keys=[m.get('key') for m in msgs]
            if len(set(keys))!=len(keys):issues.append('duplicate_keys')
            for h,a in data.get('assets',{}).items():
                try:
                    p=safe_path(out.parent,a['file'])
                    if not re.fullmatch('[0-9a-f]{64}',h) or not p.is_file() or digest(p)!=h:issues.append('source_asset_invalid')
                except (KeyError,ValueError,OSError,TypeError):issues.append('source_asset_invalid')
            a=data.get('audit',{});stats['missing_media']=sum(v for k,v in a.get('image_capture',{}).items() if k not in ('ok','decorative'))
            if stats['missing_media']:warnings.append('missing_media')
            if a.get('scope_status')=='VIOLATION':issues.append('scope_violation')
            if a.get('sequence_status')!='OBSERVED_CHAIN_VERIFIED':warnings.append('sequence_unverified')
            if a.get('batch_anchor_method')=='experimental':warnings.append('experimental_anchor')
        else:warnings.append('source_json_unavailable')
        for p in (out/'midia').glob('*.svg'):
            from visual import safe_svg_file
            raw=safe_path(out,p.relative_to(out).as_posix()).read_bytes()
            if safe_svg_file(raw)!=raw:warnings.append('svg_needs_review')
    except Exception:issues.append('unreadable_export')
    return {'status':'FAIL' if issues else 'WARN' if warnings else 'PASS_LOCAL','issues':sorted(set(issues)),'warnings':sorted(set(warnings)),'counts':stats,'completeness_proven':False}

def audit_library(root):
    root=root.resolve();items=[];errors=[]
    for p in sorted(root.rglob('Conversa.pdf')):
        try:
            safe_path(root,p.relative_to(root).as_posix());items.append(audit_export(p.parent))
        except (ValueError,OSError):errors.append('unsafe_output_path')
    c=root/'catalogo_conversas.json'
    if c.exists():
        try:
            d=json.loads(safe_path(root,c.name).read_text(encoding='utf-8'))
            for e in d['entries'].values():
                if e.get('state') in ('exported','warnings'):
                    path=safe_path(root,e['output'].replace('\\','/'))
                    if not (path/'Conversa.pdf').is_file():errors.append('catalog_output_missing')
                    if e.get('manifest_required') and not (path/MANIFEST).is_file():errors.append('catalog_manifest_missing')
        except Exception:errors.append('catalog_invalid')
    return {'exports':len(items),'passed':sum(i['status']=='PASS_LOCAL' for i in items),'warnings':sum(i['status']=='WARN' for i in items),'failed':sum(i['status']=='FAIL' for i in items),'catalog_issues':sorted(set(errors)),'details':items,'completeness_proven':False}

def compare(a,b):
    def load(p):return json.loads(p.read_text(encoding='utf-8-sig'))['messages']
    x,y=load(a),load(b);ax={m['key']:m for m in x};by={m['key']:m for m in y};common=ax.keys()&by.keys()
    return {'first':len(x),'second':len(y),'only_first':len(ax.keys()-by.keys()),'only_second':len(by.keys()-ax.keys()),'duplicate_keys':len(x)-len(ax)+len(y)-len(by),'common_order_equal':[m['key'] for m in x if m['key'] in common]==[m['key'] for m in y if m['key'] in common],'text_changes':sum(ax[k].get('text')!=by[k].get('text') for k in common),'formula_changes':sum(ax[k].get('formulas')!=by[k].get('formulas') for k in common),'media_reference_changes':sum([(i.get('capture',{}).get('sha256'),i.get('capture',{}).get('status')) for i in ax[k].get('images',[])]!=[(i.get('capture',{}).get('sha256'),i.get('capture',{}).get('status')) for i in by[k].get('images',[])] for k in common),'completeness_proven':False}

def main():
    p=argparse.ArgumentParser();p.add_argument('folder',type=Path);p.add_argument('--report',type=Path);a=p.parse_args();r=audit_export(a.folder) if (a.folder/'Conversa.pdf').exists() else audit_library(a.folder);text=json.dumps(r,ensure_ascii=False,indent=2);print(text)
    if a.report:
        with a.report.open('x',encoding='utf-8') as f:f.write(text)
    return 1 if r.get('status')=='FAIL' or r.get('failed') or r.get('catalog_issues') else 0
if __name__=='__main__':sys.exit(main())
