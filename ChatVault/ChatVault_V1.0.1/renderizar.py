"""Offline HTML/PDF reconstruction. Never execute captured HTML or access remote URLs."""
import argparse, base64, collections, hashlib, html, json, os, re, sys, zipfile
from pathlib import Path
from datetime import datetime
from bs4 import BeautifulSoup, Tag, NavigableString, Comment
from processar import process, write, ROOT, MIMES
from visual import EXTRA_CSS, component_attrs, svg_contrast, export_markdown, safe_svg_file
from urllib.parse import urlsplit

CSS='''@page{size:A4;margin:18mm 16mm 18mm}*{box-sizing:border-box}body{font:10.5pt/1.52 Arial,sans-serif;color:#17232d;margin:0;overflow-wrap:anywhere}h1{font-size:22pt;line-height:1.2}h2{font-size:15pt;line-height:1.3}h3{font-size:12pt}h4,h5,h6{font-size:11pt}h1,h2,h3,h4,h5,h6{margin:13px 0 6px;break-after:avoid}p{margin:5px 0 9px;orphans:3;widows:3}a{color:#135f84}header{border-bottom:2px solid #184b64;margin-bottom:18px;padding-bottom:10px}.meta,.note{font-size:9pt;color:#52636f}.message{margin:0 0 16px;border-top:1px solid #b8c7d0;padding-top:9px}.role{font: bold 9pt Arial;color:#174b66;letter-spacing:.6px;margin-bottom:9px;break-after:avoid}.user{background:#eef4f7;padding:10px 12px;border-radius:5px}.user .content{white-space:pre-wrap}.assistant .content{white-space:normal}pre{white-space:pre-wrap;overflow-wrap:anywhere;font:9pt/1.4 Consolas,monospace;background:#f0f3f5;padding:9px;border:1px solid #dbe2e7;tab-size:4}code{font-family:Consolas,monospace;background:#eef2f4}pre code{background:none}table{border-collapse:collapse;width:100%;margin:8px 0 14px;font-size:9pt;table-layout:auto}thead{display:table-header-group}tr{break-inside:avoid}td,th{padding:5px 6px;border:1px solid #cbd5dc;vertical-align:top;overflow-wrap:anywhere}th{background:#e8eff3;text-align:left}img{display:block;max-width:100%;max-height:175mm;object-fit:contain;height:auto;margin:8px auto;break-inside:avoid}svg{max-width:100%;max-height:205mm;break-inside:avoid}math[display=block]{display:block;margin:8px auto;text-align:center;break-inside:avoid}math{font-size:1.12em}menclose[notation=box]{border:1px solid currentColor;padding:3px}blockquote{border-left:3px solid #9bb5c4;padding-left:10px;margin-left:0;color:#425563}.missing,.formula-fallback{color:#71421b;border:1px dashed #be9c76;background:#fff8ed;padding:6px;margin:5px 0;white-space:pre-wrap}.formula-fallback{font-family:monospace}.content>div{margin:3px 0}li{margin:3px 0}hr{border:0;border-top:1px solid #ccd5db}.cv-diagram{display:block;margin:8px auto}.cv-inline{display:inline-block;vertical-align:middle;max-height:1.3em;margin:0}'''
CSS+=EXTRA_CSS
DROP={'script','style','iframe','object','embed','link','meta','base','form','input','select','textarea','button','video','audio','noscript','template','foreignobject','animate','set','animatemotion','animatetransform'}
TAGS=set('div span p h1 h2 h3 h4 h5 h6 strong b em i u s del ins mark small sub sup br hr pre code blockquote ul ol li dl dt dd table thead tbody tfoot tr th td caption a figure figcaption details summary kbd samp'.split())
MATH=set('math semantics annotation mrow mi mn mo mtext ms mspace mfrac msqrt mroot mstyle merror mpadded mphantom mfenced menclose msub msup msubsup munder mover munderover mmultiscripts mprescripts none mtable mtr mtd maligngroup malignmark'.split())
SVG=set('svg g path rect circle ellipse line polyline polygon text tspan defs lineargradient radialgradient stop clippath mask pattern title desc'.split())
SVG_ATTR=set('viewbox width height x y x1 y1 x2 y2 cx cy r rx ry d points transform fill fill-opacity stroke stroke-width stroke-opacity stroke-linecap stroke-linejoin stroke-dasharray stroke-dashoffset opacity text-anchor dominant-baseline font-size font-weight font-family dx dy offset stop-color stop-opacity gradientunits gradienttransform preserveaspectratio clip-path mask id'.split())
MATH_ATTR=set('display mathvariant mathsize mathcolor mathbackground displaystyle scriptlevel stretchy fence separator accent accentunder movablelimits lspace rspace minsize maxsize symmetric largeop notation linethickness bevelled numalign denomalign width height depth voffset lquote rquote open close separators columnalign rowalign columnspacing rowspacing columnspan rowspan encoding xmlns'.split())

def soup(s):return BeautifulSoup(s or '', 'html.parser')
def esc(s):return html.escape(str(s),quote=True)
def native_id(m):
    r=soup(m.get('html')).find()
    if r:
        for attr in ('data-dil-message-id','data-accepted-prompt-id','data-message-id'):
            if r.get(attr):return (m.get('role'),r[attr])
    return (m.get('role'),m.get('id') or m.get('key'))

def dedup(msgs):
    out=[];ids={};n=0
    for m in msgs:
        k=native_id(m)
        if k[1] is None:out.append(m);continue
        if k not in ids:ids[k]=len(out);out.append(m);continue
        old=out[ids[k]];n+=1
        def quality(x):return (sum(i.get('capture',{}).get('status')=='ok' for i in x.get('images',[])),len(x.get('formulas',[])),len(x.get('text','')),len(x.get('html','')))
        if quality(m)>quality(old):out[ids[k]]=m
    return out,n

def valid_asset(ref, base, assets):
    h=ref.get('sha256','');a=assets.get(h,{})
    if ref.get('status')!='ok' or not re.fullmatch('[0-9a-f]{64}',h):return None
    name=a.get('file') or ref.get('file');mime=a.get('mime') or ref.get('mime')
    if mime not in MIMES or not name:return None
    p=(base/name).resolve()
    if not p.is_relative_to(base.resolve()) or not p.is_file() or p.stat().st_size>24*1024**2:return None
    raw=p.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=h:return None
    return 'data:'+mime+';base64,'+base64.b64encode(raw).decode()

def safe_attrs(node, allowed):
    out=[]
    for k,v in node.attrs.items():
        if k not in allowed:continue
        if isinstance(v,list):v=' '.join(v)
        if len(v)>100000 or re.search(r'javascript:|https?:|data:|@import|expression\s*\(',v,re.I) and k!='xmlns':continue
        if ('\\' in v or '/*' in v or re.search(r'url\s*\(',v,re.I)) and not re.fullmatch(r'url\(#[\w.-]+\)',v):continue
        out.append(f' {k}="{esc(v)}"')
    return ''.join(out)

def render_message(m,base,assets,c):
    s=soup(m.get('html'))
    # Promote leading header rows from tbody into actual thead, enabling print repetition.
    for table in s.find_all('table'):
        if table.find('thead',recursive=False):continue
        rows=table.find_all('tr',recursive=False)
        if not rows:
            tb=table.find('tbody',recursive=False);rows=tb.find_all('tr',recursive=False) if tb else []
        headers=[]
        for row in rows:
            cells=row.find_all(['th','td'],recursive=False)
            if cells and all(cell.name=='th' for cell in cells):headers.append(row)
            else:break
        if headers:
            head=s.new_tag('thead');headers[0].parent.insert_before(head) if headers[0].parent.name=='tbody' else headers[0].insert_before(head)
            for row in headers:head.append(row.extract())
            c['table_headers_reconstructed']+=1
    images=m.get('images',[]); canvases=m.get('canvas_captures',[]); ii=ci=0; used_i=set();used_c=set()
    def media(ref,alt,decor=False):
        if decor or ref.get('status')=='decorative':c['decorative_images']+=1;return ''
        u=valid_asset(ref,base,assets)
        if u:
            c['media_rendered']+=1
            if u.startswith('data:image/svg+xml;base64,'):
                c['svg_asset_rendered']+=1
                raw=safe_svg_file(base64.b64decode(u.split(',',1)[1]))
                if raw is None:
                    c['media_rendered']-=1;c['svg_asset_rendered']-=1;c['media_missing']+=1
                    return '<div class="missing">[SVG inválido ou não suportado]</div>'
                raw,changed=svg_contrast(raw);c['svg_contrast_corrected']+=int(changed)
                u='data:image/svg+xml;base64,'+base64.b64encode(raw).decode()
            else:c['raster_media_rendered']+=1
            return f'<img src="{u}" alt="{esc(alt)}">' 
        c['media_missing']+=1;return '<div class="missing">[Imagem indisponível'+(': '+esc(alt) if alt else '')+']</div>'
    def rec(x,mode=''):
        nonlocal ii,ci
        if isinstance(x,Comment):return ''
        if isinstance(x,NavigableString):return esc(x)
        if not isinstance(x,Tag):return ''
        t=x.name.lower();cl=x.get('class',[])
        if t=='button':
            return ''.join(rec(y) for y in x.find_all(['img','canvas'],recursive=True))
        if t in DROP:return ''
        if x.has_attr('hidden') or x.get('aria-hidden')=='true' and mode!='math' and t!='svg':return ''
        if t=='img':
            try:j=int(x.get('data-cv-image',ii))
            except ValueError:j=ii
            ii+=1
            if not x.has_attr('data-cv-image'):
                src=x.get('src','');match=next((k for k,v in enumerate(images) if k not in used_i and v.get('src')==src),None)
                if match is not None:j=match
                elif j in used_i:j=next((k for k in range(len(images)) if k not in used_i),j)
            used_i.add(j);i=images[j] if 0<=j<len(images) else {};src=i.get('src','');decor=i.get('decorative') or ('/s2/favicons?' in src and 0<i.get('width',0)<=32 and 0<i.get('height',0)<=32)
            return media(i.get('capture',{}),i.get('alt') or x.get('alt',''),decor)
        if t=='canvas':
            try:j=int(x.get('data-cv-canvas',ci))
            except ValueError:j=ci
            ci+=1;used_c.add(j);return media(canvases[j] if 0<=j<len(canvases) else {},'Canvas')
        if mode=='':
            if t=='math' or any(v=='katex' for v in cl) or t=='mjx-container' or x.has_attr('data-latex') or x.has_attr('data-tex'):
                math=x if t=='math' else x.find('math');latex=x.get('data-latex') or x.get('data-tex');a=x.find('annotation',attrs={'encoding':'application/x-tex'});latex=latex or (a.get_text() if a else '')
                if math and math.find(['mi','mn','mo','mtext','mfrac','mrow','msqrt','msup','msub']):c['mathml_rendered']+=1;return rec(math,'math')
                c['math_fallback']+=1;return '<div class="formula-fallback">'+esc(latex or x.get_text(' ',strip=True) or '[Fórmula indisponível]')+'</div>'
            if t=='svg':
                w=x.get('width','');h=x.get('height','');vb=x.get('viewbox','')
                if w in ('1em','20','16','24') and h in ('1em','20','16','24') or vb in ('0 0 24 24','0 0 20 20','0 0 6 6') and not x.find('text'):c['decorative_svg']+=1;return ''
                c['svg_rendered']+=1;graphic=rec(x,'svg')
                if 'recharts-surface' in cl:
                    c['charts_reflowed']+=1;return '<figure class="cv-chart-figure">'+graphic+'</figure>'
                return graphic
        if mode=='math':
            if t not in MATH:return ''
            return f'<{t}{safe_attrs(x,MATH_ATTR)}>'+''.join(rec(y,'math') for y in x.children)+f'</{t}>'
        if mode=='svg':
            if t not in SVG:return ''
            return f'<{t}{safe_attrs(x,SVG_ATTR)}>'+''.join(rec(y,'svg') for y in x.children)+f'</{t}>'
        inner=''.join(rec(y) for y in x.children)
        if t not in TAGS:return inner
        if t=='a':
            href=x.get('href','');attr=''
            if re.match(r'^https?://',href,re.I) and not re.search(r'[\x00-\x20]',href):
                try:
                    u=urlsplit(href)
                    if u.hostname and not u.username and not u.password:attr=' href="'+esc(href)+'"';c['external_links_html']+=1
                except ValueError:pass
            if not attr and href:c['links_unavailable']+=1
        else:attr=safe_attrs(x,{'colspan','rowspan','start','scope','reversed'})
        if t in ('div','span','p','section'):attr+=component_attrs(x,c)
        if t in ('br','hr'):return '<'+t+'>'
        if t=='table':c['tables']+=1
        if t=='pre':c['code_blocks']+=1
        return f'<{t}{attr}>'+inner+f'</{t}>'
    before=c['mathml_rendered']+c['math_fallback'];content=''.join(rec(x) for x in s.contents)
    # Preserve formula metadata when no corresponding HTML formula survived.
    if c['mathml_rendered']+c['math_fallback']==before:
        for f in m.get('formulas',[]):
            fm=soup(f.get('mathml')).find('math')
            if fm and fm.find(['mi','mn','mo','mrow']):content+=rec(fm);c['math_appended']+=1
            else:content+='<div class="formula-fallback">'+esc(f.get('latex') or '[Fórmula indisponível]')+'</div>';c['math_fallback']+=1
    if not soup(content).get_text(strip=True) and not soup(content).find(['img','svg','math']) and m.get('text'):content='<pre>'+esc(m['text'])+'</pre>';c['text_fallback']+=1
    # Legacy capture can have media removed from cloned DOM. Preserve the remainder explicitly.
    for j,i in enumerate(images):
        if j not in used_i:
            src=i.get('src','');decor=i.get('decorative') or ('/s2/favicons?' in src and 0<i.get('width',0)<=32 and 0<i.get('height',0)<=32)
            content+=media(i.get('capture',{}),i.get('alt',''),decor)
            if not decor:c['media_appended']+=1
    for j,i in enumerate(canvases):
        if j not in used_c:content+=media(i,'Canvas');c['media_appended']+=1
    return content

def build_html(data,base):
    msgs,dupes=dedup(data['messages']); c=collections.Counter({'messages_input':len(data['messages']),'messages_rendered':len(msgs),'duplicates_removed':dupes})
    blocks=[];toc=[];audit=data.get('audit',{});roles={'user':'USUÁRIO','assistant':'ASSISTENTE','tool':'FERRAMENTA','system':'SISTEMA','developer':'DESENVOLVEDOR'}
    for j,m in enumerate(msgs,1):
        role=m.get('role');cls='user' if role=='user' else 'assistant';content=render_message(m,base,data.get('assets',{}),c)
        toc.append(f'<li><a href="#m{j}">{j:04d} · {roles.get(role,"NÃO IDENTIFICADO")}</a></li>')
        blocks.append(f'<section class="message {cls}" id="m{j}"><div class="role">{j:04d} · {roles.get(role,"NÃO IDENTIFICADO")}</div><div class="content">{content}</div></section>')
    c['formulas_input']=sum(len(m.get('formulas',[])) for m in msgs);c['images_input']=sum(len(m.get('images',[]))+len(m.get('canvas_captures',[])) for m in msgs)
    title=data.get('source',{}).get('title') or 'Conversa exportada';warning='Ordem inferida; ambiguidades detectadas. ' if audit.get('ordering_ambiguous') or audit.get('ordering_cycle') else ''
    if audit.get('scope_status') not in ('LOCKED','ANCHORED'):warning+='Isolamento da origem não verificado; recapture com V0.6 se necessário. '
    if audit.get('version') in ('0.6.0','0.6.1','0.6.2','0.6.3','0.6.4','0.6.5') and audit.get('sequence_status')!='OBSERVED_CHAIN_VERIFIED':warning+='Sequência não verificada; a captura pode estar incompleta. '
    if audit.get('missing_interlocutor'):warning+='Interlocutor ausente; conteúdo potencialmente incompleto. '
    if audit.get('batch_anchor_method') in ('experimental','unknown'):warning+='Início inferido experimentalmente; sem confirmação humana. '
    if audit.get('visual_fallback',{}).get('image_references'):warning+='Algumas imagens são recortes da apresentação visível, não arquivos originais. '
    if audit.get('boundary_reached') and not all(audit['boundary_reached'].values()):warning+='Limites da conversa não atingidos. '
    warning+='Captura não certificada como integral. Elementos interativos foram convertidos para representação estática.'
    doc='<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; img-src data:; style-src \'unsafe-inline\'; base-uri \'none\'; form-action \'none\'"><title>'+esc(title)+'</title><style>'+CSS+'</style></head><body><header><div class="meta">CHATVAULT · ARQUIVO LOCAL · V1.0 RC1</div><h1>'+esc(title)+'</h1><div class="meta">'+str(len(msgs))+' mensagens | '+str(c['mathml_rendered'])+' fórmulas MathML | '+str(c['raster_media_rendered'])+' imagens raster | '+str(c['svg_asset_rendered']+c['svg_rendered'])+' SVGs</div><p class="note">'+esc(warning)+'</p></header><nav class="cv-toc"><h2>Índice de mensagens</h2><ul>'+''.join(toc)+'</ul></nav>'+''.join(blocks)+'</body></html>'
    return doc,dict(c)

def render(source,output=None):
    from playwright.sync_api import sync_playwright
    import pymupdf as fitz
    source=source.resolve();data=json.loads(source.read_text(encoding='utf-8-sig'))
    if data.get('schema')=='chatvault.capture':_,_,target=process(source);source=target/'conversa_local.json';data=json.loads(source.read_text(encoding='utf-8'))
    if not data.get('messages'):raise ValueError('Nenhuma mensagem para renderizar')
    output=output or source.parent/('EXPORTACAO_V064_'+datetime.now().strftime('%Y%m%d_%H%M%S_%f'));output.mkdir(parents=True,exist_ok=False)
    doc,c=build_html(data,source.parent);(output/'Conversa.html').write_text(doc,encoding='utf-8');blocked=[]
    c['markdown_media_references']=export_markdown(doc,output)
    with sync_playwright() as p:
        opts={'headless':True};exe=os.getenv('CHATVAULT_CHROMIUM')
        if exe:opts['executable_path']=exe
        browser=p.chromium.launch(**opts)
        try:
            page=browser.new_page(java_script_enabled=False,viewport={'width':673,'height':1123});page.route('**/*',lambda route:(blocked.append(1),route.abort()));page.set_content(doc,wait_until='load',timeout=120000)
            # JS from trusted automation only; page scripts remain disabled.
            metrics=page.evaluate('''()=>({broken_images:[...document.images].filter(i=>!i.complete||!i.naturalWidth).length,math_elements:document.querySelectorAll('math').length,wide_elements:[...document.querySelectorAll('table,pre,math,svg')].filter(e=>e.getBoundingClientRect().width>document.body.clientWidth+2).length})''')
            page.pdf(path=str(output/'Conversa.pdf'),format='A4',print_background=True,prefer_css_page_size=True,display_header_footer=True,header_template='<span></span>',footer_template='<div style="font:8px Arial;color:#60717c;width:100%;text-align:center">ChatVault · <span class="pageNumber"></span> / <span class="totalPages"></span></div>')
        finally:browser.close()
    # Use actual printed role positions, not guessed page numbers. TOC links are generated by Chromium.
    with fitz.open(output/'Conversa.pdf') as pdf:
        toc=[];targets={};link_counts=collections.Counter();raster_count=0
        for idx,pg in enumerate(pdf):
            for link in pg.get_links():
                kind=link.get('kind');link_counts[kind]+=1
                # Chromium emits resolved named destinations for HTML anchors.
                name=link.get('nameddest','');dest=link.get('page',-1)
                if kind in (fitz.LINK_NAMED,fitz.LINK_GOTO) and isinstance(dest,int) and 0<=dest<len(pdf):
                    link_counts['resolved_internal']+=1
                    match=re.fullmatch(r'm(\d+)',name)
                    if match:targets[int(match[1])]=dest+1
            raster_count+=len(pg.get_image_info())
        # Derive bookmarks from the actual role headers and prefer verified named destinations.
        role_pattern=re.compile(r'\s*(\d{4,}) · (USUÁRIO|ASSISTENTE|FERRAMENTA|SISTEMA|DESENVOLVEDOR|NÃO IDENTIFICADO)\s*')
        roles={}
        for idx,pg in enumerate(pdf):
            for line in pg.get_text().splitlines():
                match=role_pattern.fullmatch(line)
                if match:roles[int(match[1])]=(match[2],idx+1)
        for key in sorted(k for k in roles if 1<=k<=c['messages_rendered']):
            label,found=roles[key];toc.append([1,f'{key:04d} · {label}',targets.get(key,found)])
        pdf.set_toc(toc);pdf.saveIncr()
        c['pdf_bookmarks']=len(toc);c['pdf_internal_links']=link_counts['resolved_internal'];c['pdf_external_links']=link_counts[fitz.LINK_URI];c['pdf_raster_image_occurrences']=raster_count
        c['pdf_pages']=len(pdf);c['pdf_text_characters']=sum(len(p.get_text()) for p in pdf);c['pdf_size_bytes']=(output/'Conversa.pdf').stat().st_size
    c.update(metrics);c['scope_status']=data.get('audit',{}).get('scope_status') if data.get('audit',{}).get('scope_status') in ('LOCKED','ANCHORED','VIOLATION','UNVERIFIED','LEGACY_UNVERIFIED') else 'LEGACY_UNVERIFIED';c['render_version']='0.6.4';c['blocked_network_requests']=len(blocked);c['ordering_ambiguous']=bool(data.get('audit',{}).get('ordering_ambiguous'));c['ordering_cycle']=bool(data.get('audit',{}).get('ordering_cycle'));c['completeness_proven']=False;c['sequence_status']='OBSERVED_CHAIN_VERIFIED' if data.get('audit',{}).get('sequence_status')=='OBSERVED_CHAIN_VERIFIED' else 'UNVERIFIED';c['visual_crop_references']=int(data.get('audit',{}).get('visual_fallback',{}).get('image_references',0));c['status']='RENDERED_WITH_WARNINGS' if any([c.get('media_missing'),c.get('math_fallback'),c.get('broken_images'),c.get('wide_elements'),c['ordering_ambiguous'],c['ordering_cycle'],c.get('formulas_input')!=c.get('mathml_rendered',0)+c.get('math_fallback',0),c.get('pdf_bookmarks')!=c.get('messages_rendered'),c.get('pdf_internal_links',0)<c.get('messages_rendered',0),c.get('pdf_external_links',0)<c.get('external_links_html',0),c.get('links_unavailable'),c['scope_status'] not in ('LOCKED','ANCHORED'),data.get('audit',{}).get('version') in ('0.6.0','0.6.1','0.6.2','0.6.3','0.6.4','0.6.5') and data.get('audit',{}).get('sequence_status')!='OBSERVED_CHAIN_VERIFIED']) else 'RENDERED_NOT_CERTIFIED'
    if data.get('audit',{}).get('batch_anchor_method') in ('human','experimental','unknown'):
        c['batch_anchor_method']=data['audit']['batch_anchor_method']
        if c['batch_anchor_method']!='human':c['status']='RENDERED_WITH_WARNINGS'
    write(output/'auditoria_renderizacao.json',c)
    from integridade import seal_export
    seal_export(output,source)
    z=output.parent/('RESULTADOS_CHATVAULT_V064_'+output.name+'.zip')
    with zipfile.ZipFile(z,'w',zipfile.ZIP_DEFLATED) as f:f.write(output/'auditoria_renderizacao.json','auditoria_renderizacao.json')
    return c,output,z

def main():
    p=argparse.ArgumentParser();p.add_argument('source',nargs='?');a=p.parse_args();source=a.source
    if not source:
        try:
            from tkinter import Tk,filedialog
            root=Tk();root.withdraw();source=filedialog.askopenfilename(title='Selecione conversa_local.json ou CHATVAULT_CAPTURA',filetypes=[('JSON','*.json')]);root.destroy()
        except Exception:source=input('Caminho do JSON: ').strip('" ')
    if not source:return 2
    try:c,out,z=render(Path(source));print(json.dumps(c,ensure_ascii=False,indent=2));print('PDF, HTML e Markdown PRIVADOS:',out);print('ZIP DE METRICAS:',z);return 0
    except Exception as e:print('FALHA:',type(e).__name__,str(e));return 1
if __name__=='__main__':sys.exit(main())
