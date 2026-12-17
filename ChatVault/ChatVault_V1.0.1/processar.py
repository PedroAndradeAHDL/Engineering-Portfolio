"""ChatVault V0.6: validate local capture and separate private data from metrics."""
import argparse, base64, collections, hashlib, heapq, json, re, sys, zipfile
from datetime import datetime
from pathlib import Path
from html.parser import HTMLParser
ROOT=Path(__file__).resolve().parent
MIMES={'image/png':'.png','image/jpeg':'.jpg','image/webp':'.webp','image/gif':'.gif','image/svg+xml':'.svg','image/avif':'.avif','image/bmp':'.bmp','image/x-icon':'.ico'}
COUNTS=('code','tables','svg','canvas','links','video','audio','iframes','attachments')
STATES={'ok','disabled','no_src','too_large','total_budget','unavailable_or_cors','not_loaded','too_many_pixels','canvas_unavailable','decorative'}
def fixed(value, allowed): return value if isinstance(value,str) and value in allowed else 'unknown'
def num(v):return v if type(v) in (int,float) and 0<=v<1e12 else 0
def write(path,obj):path.write_text(json.dumps(obj,ensure_ascii=False,indent=2),encoding='utf-8')
def order(messages,edges):
    keys=[m['key'] for m in messages];rank={k:i for i,k in enumerate(keys)}
    if len(rank)!=len(keys):raise ValueError('chaves duplicadas no JSON')
    nxt=collections.defaultdict(set);deg=dict.fromkeys(keys,0)
    for a,b in edges:
        if a in deg and b in deg and a!=b and b not in nxt[a]:nxt[a].add(b);deg[b]+=1
    q=[(rank[k],k) for k in keys if not deg[k]];heapq.heapify(q);out=[];ambiguous=False
    while q:
        ambiguous|=len(q)>1
        _,k=heapq.heappop(q);out.append(k)
        for b in nxt[k]:
            deg[b]-=1
            if not deg[b]:heapq.heappush(q,(rank[b],b))
    cyclic=len(out)!=len(keys)
    if cyclic:
        seen=set(out);out.extend(k for k in keys if k not in seen)
    by={m['key']:m for m in messages}
    return [by[k] for k in out],cyclic,ambiguous

class ImageFileLabels(HTMLParser):
    """Count image-file references in accessible Open labels; not embedded image evidence."""
    def __init__(self):super().__init__(convert_charrefs=True);self.count=0
    def handle_starttag(self,tag,attrs):
        label=dict(attrs).get('aria-label') or ''
        if re.match(r'^Open\s',label,re.I) and re.search(r'\.(?:png|jpe?g|webp|gif|bmp|svg|avif)\b|\b(?:PNG|JPEG|JPG|WEBP|GIF|BMP|SVG|AVIF)\b',label,re.I):self.count+=1

def media_role_audit(messages):
    out={}
    for m in messages:
        role=fixed(m.get('role'),{'user','assistant','tool','system','developer'});r=out.setdefault(role,dict.fromkeys(('messages','messages_with_inline_media','image_references','image_recovered','image_unavailable','canvas_references','canvas_recovered','image_file_labels','messages_with_file_labels_without_inline_media'),0))
        imgs=[i for i in m.get('images',[]) if not i.get('decorative') and i.get('capture',{}).get('status')!='decorative'];can=m.get('canvas_captures',[])
        r['messages']+=1;r['messages_with_inline_media']+=bool(imgs or can);r['image_references']+=len(imgs);r['image_recovered']+=sum(i.get('capture',{}).get('status')=='ok' for i in imgs);r['image_unavailable']+=sum(i.get('capture',{}).get('status')!='ok' for i in imgs);r['canvas_references']+=len(can);r['canvas_recovered']+=sum(c.get('status')=='ok' for c in can)
        h=m.get('html','')
        if isinstance(h,str) and 'aria-label' in h and 'Open ' in h:
            parser=ImageFileLabels();parser.feed(h);parser.close();r['image_file_labels']+=parser.count;r['messages_with_file_labels_without_inline_media']+=bool(parser.count and not (imgs or can))
    return out

def process(source,results=ROOT/'RESULTADOS'):
    if source.stat().st_size>2*1024**3:raise ValueError('JSON acima do limite de 2 GiB desta bancada')
    data=json.loads(source.read_text(encoding='utf-8-sig'))
    if data.get('schema')!='chatvault.capture' or data.get('version') not in ('0.2.0','0.2.1','0.2.2','0.3.0','0.5.0','0.6.0','0.6.1','0.6.2','0.6.3','0.6.4','0.6.5'):raise ValueError('JSON nao e uma captura ChatVault suportada')
    messages,cycle,ambiguous=order(data['messages'],data['edges'])
    target=results/datetime.now().strftime('%Y%m%d_%H%M%S_%f');target.mkdir(parents=True);(target/'imagens').mkdir()
    assets={};bad=0;total=0
    for a in data['assets']:
        try:
            h=a['sha256'];mime=a['mime'];size=a['bytes']
            if not re.fullmatch('[0-9a-f]{64}',h) or mime not in MIMES or type(size)!=int or not 0<=size<=24*1024**2:raise ValueError()
            if len(a['data'])>4*((24*1024**2+2)//3):raise ValueError()
            raw=base64.b64decode(a['data'],validate=True)
            if len(raw)!=size or hashlib.sha256(raw).hexdigest()!=h:raise ValueError()
            if h not in assets:
                # Raw SVG is private evidence; do not expose it as an executable .svg file.
                name='imagens/'+h+('.svg.raw' if mime=='image/svg+xml' else MIMES[mime]);(target/name).write_bytes(raw);total+=size;assets[h]={'file':name,'bytes':size,'mime':mime}
        except (ValueError,KeyError,TypeError):bad+=1
    roles=collections.Counter();elements=collections.Counter();math=collections.Counter();images=collections.Counter();canvas=collections.Counter();methods=collections.Counter();identities=collections.Counter();missing=0;turns=[]
    for m in messages:
        roles[fixed(m['role'],{'user','assistant','tool','system','developer'})]+=1
        identities[fixed(m['key'].split(':')[0],{'id','turn','hash'})]+=1
        if type(m.get('turn')) is int:turns.append(m['turn'])
        for k in COUNTS:elements[k]+=num(m['counts'].get(k))
        elements['characters']+=len(m['text']);elements['formulas']+=len(m['formulas']);elements['images']+=len(m['images'])
        for f in m['formulas']:
            math['latex' if f.get('latex') else 'no_latex']+=1
            if f.get('mathml'):math['mathml']+=1
        for arr,counter in [([i['capture'] for i in m['images']],images),(m.get('canvas_captures',[]),canvas)]:
            for c in arr:
                state=fixed(c.get('status'),STATES)
                if state=='ok':
                    if c.get('sha256') not in assets:state='missing_or_invalid_asset';missing+=1
                    else:c.update(assets[c['sha256']]);methods[fixed(c.get('method'),{'original_fetch','canvas_fallback','canvas','visible_crop','extension_fetch','isolated_crop'})]+=1
                c['status']=state;counter[state]+=1
    trace=[]
    for t in data['trace']:
        trace.append({'direction':t['direction'] if t['direction'] in (-1,1) else 0,'state':{k:num(t['state'].get(k)) for k in ('top','height','viewport')},'dom_count':num(t.get('dom_count')),'captured':num(t.get('captured')),'total':num(t.get('total')),'selector':fixed(t.get('selector'),{'role','turn_fallback','message_id','manual','native'})})
    if data['version'] in ('0.6.2','0.6.3','0.6.4','0.6.5'):
        for row,t in zip(trace,data['trace']):
            st=t.get('structure',{});row['structure']={k:num(st.get(k)) for k in ('near_viewport','offscreen_included','excluded_empty','excluded_scroll_scope','deferred_remote')}
    boundaries={k:data['boundaries'].get(k) is True for k in ('top','bottom')}
    errors=[fixed(e,{'no_messages','page_changed','capture_error','ambiguous_scope','no_visible_scope','scope_changed','scroll_scope_changed','reload_required','top_not_reached','anchor_changed','stopped_before_anchor','snapshot_collision','order_gap','empty_boundary','message_scope_changed','missing_interlocutor'}) for e in data['errors']]
    missing_interlocutor=bool(messages and (not roles.get('user') or not roles.get('assistant')))
    issues=missing_interlocutor or not all(boundaries.values()) or data['stopped'] or errors or bad or missing or cycle or ambiguous or data['collisions'] or any(k not in ('ok','decorative') for k in images) or any(k!='ok' for k in canvas)
    report={'version':data['version'],'status':'NO_MESSAGES' if not messages else 'DIAGNOSTIC_WITH_WARNINGS' if issues else 'DIAGNOSTIC_ONLY','messages':len(messages),'roles':dict(roles),'identities':dict(identities),'element_counts':dict(elements),'math':dict(math),'image_capture':dict(images),'canvas_capture':dict(canvas),'capture_methods':dict(methods),'asset_bytes':total,'valid_unique_assets':len(assets),'invalid_assets':bad,'missing_asset_references':missing,'boundary_reached':boundaries,'stopped':data['stopped'] is True,'scroll_samples':len(trace),'max_dom_messages':max((x['dom_count'] for x in trace),default=0),'same_snapshot_key_collisions':num(data['collisions']),'changed_observations':num(data['changes']),'ordering_cycle':cycle,'ordering_ambiguous':ambiguous,'numbered_turns':len(set(turns)),'numbered_turn_gaps':max(turns)-min(turns)+1-len(set(turns)) if turns else None,'errors':errors,'completeness_proven':False}
    report['missing_interlocutor']=missing_interlocutor
    report['media_by_role']=media_role_audit(messages)
    diagnostic=data.get('diagnostic',{})
    probe_keys=('native_user','native_assistant','selection_assistant','main','visible_main','role','turn','message_id','article','markdown','prose','main_role','scroll_anchor','sections','paragraphs','divs','buttons','composer','iframes','main_text_chars','main_children','main_visible_boxes','main_data_attrs','main_math','main_images','open_shadow_roots','shadow_role','shadow_turn','shadow_message_id','same_origin_frames','frame_messages')
    failure=diagnostic.get('failure') or {}
    report['probe']={k:{p:num(diagnostic.get(k,{}).get(p)) for p in probe_keys} for k in ('initialProbe','finalProbe')}
    report['scope_status']='LEGACY_UNVERIFIED' if data['version'] not in ('0.5.0','0.6.0','0.6.1','0.6.2','0.6.3','0.6.4','0.6.5') else 'VIOLATION' if diagnostic.get('scopeViolation') is True else 'LOCKED' if diagnostic.get('scopeLocked') is True else 'UNVERIFIED'
    if report['scope_status'] in ('VIOLATION','UNVERIFIED') and messages:report['status']='DIAGNOSTIC_WITH_WARNINGS'
    # Independently verify the observed sequence; IDs stay in the private capture only.
    if data['version'] in ('0.6.0','0.6.1','0.6.2','0.6.3','0.6.4','0.6.5'):
        known={m['key'] for m in messages};covered=set();observed_edges=set();previous=[];first=last=None;gaps=0;invalid=0
        for sample in data['trace']:
            ks=sample.get('keys')
            if not isinstance(ks,list) or any(not isinstance(k,str) for k in ks):invalid+=1;continue
            if sample.get('direction')!=1 or len(ks)!=sample.get('captured') or len(ks)!=len(set(ks)):invalid+=1
            if any(k not in known for k in ks):invalid+=1
            if ks:
                if previous and not set(previous).intersection(ks):gaps+=1
                if first is None:first=ks[0]
                last=ks[-1];previous=ks;covered.update(ks);observed_edges.update(zip(ks,ks[1:]))
        declared_edges={tuple(e) for e in data['edges'] if isinstance(e,list) and len(e)==2 and all(isinstance(k,str) for k in e)}
        edges_match=declared_edges==observed_edges
        anchors_match=bool(messages and first==diagnostic.get('firstKey')==messages[0]['key'] and last==diagnostic.get('lastKey')==messages[-1]['key'])
        anchored=diagnostic.get('freshNavigation') is True and diagnostic.get('anchorConfirmed') is True and report['scope_status']=='LOCKED'
        if report['scope_status']!='VIOLATION':report['scope_status']='ANCHORED' if anchored else 'UNVERIFIED'
        verified=bool(not missing_interlocutor and anchored and all(boundaries.values()) and not errors and not data['stopped'] and not cycle and not ambiguous and not gaps and not invalid and not data['collisions'] and not diagnostic.get('orderGaps') and covered==known and edges_match and anchors_match)
        report['sequence_status']='OBSERVED_CHAIN_VERIFIED' if verified else 'UNVERIFIED'
        report['sequence_evidence']={'observed_messages':len(covered),'missing_observations':len(known-covered),'unknown_observations':len(covered-known),'overlap_gaps':gaps,'extractor_reported_gaps':num(diagnostic.get('orderGaps')),'invalid_snapshots':invalid,'edges_match':edges_match,'anchors_match':anchors_match,'fresh_navigation':diagnostic.get('freshNavigation') is True,'anchor_confirmed':diagnostic.get('anchorConfirmed') is True}
        report['visual_fallback']={'enabled':diagnostic.get('visualEnabled') is True,'attempts':num(diagnostic.get('visualAttempts')),'unique_successes':num(diagnostic.get('visualSuccess')),'image_references':methods.get('visible_crop',0)+methods.get('isolated_crop',0)}
        if messages and not verified:report['status']='DIAGNOSTIC_WITH_WARNINGS'
    if data['version'] in ('0.6.1','0.6.2','0.6.3','0.6.4','0.6.5'):
        reasons={'detached','not_loaded','page_hidden','page_unfocused','viewport_zoom','outside_viewport','ancestor_clip','occluded','transport_error','worker_rejected','geometry_changed','invalid_crop','worker_busy','sender_invalid','rect_invalid','tab_changed','scale_mismatch','crop_bounds','too_large','total_budget','permission_denied','capture_rate_limit','worker_api_error','window_unfocused','image_source_changed','image_cannot_fit','image_not_hit','isolated_load_failed','isolated_geometry','isolated_obstructed'}
        counts=collections.Counter()
        for k,v in diagnostic.get('visualReasons',{}).items():counts[fixed(k,reasons)]+=num(v)
        report['visual_fallback']['rejection_reasons']=dict(counts)
        report['adaptive_capture']={k:num(diagnostic.get(k)) for k in ('seekPasses','seekSamples','gapRecoveries','gapAttempts','emptyRetries')}
    if data['version'] in ('0.6.2','0.6.3','0.6.4','0.6.5'):
        st=diagnostic.get('structuralStats',{});report['structural_capture']={k:num(st.get(k)) for k in ('snapshots','near_viewport','offscreen_included','excluded_empty','excluded_scroll_scope','deferred_remote','snapshots_with_offscreen','offscreen_only_snapshots')}
    if data['version'] in ('0.6.3','0.6.4','0.6.5'):
        st=diagnostic.get('visualRevisit',{});report['visual_revisit']={k:num(st.get(k)) for k in ('targets','attempts','successes','not_found','skipped')}
    if data['version'] in ('0.6.4','0.6.5'):
        st=diagnostic.get('externalRecovery',{});report['external_recovery']={k:num(st.get(k)) for k in ('direct_attempts','direct_successes','isolated_attempts','isolated_successes')}
        reasons={'permission_denied','sender_invalid','source_invalid','tab_changed','http_error','not_image','too_large','decode_failed','fetch_error','transport_error','worker_api_error','total_budget'}
        counts=collections.Counter()
        for k,v in st.get('direct_reasons',{}).items():counts[fixed(k,reasons)]+=num(v)
        report['external_recovery']['direct_reasons']=dict(counts)
    if isinstance(diagnostic.get('navigationStats'),dict):
        st=diagnostic['navigationStats'];report['navigation_validation']={k:num(st.get(k)) for k in ('accepted_url_changes','rejected_url_changes')}
    if isinstance(data.get('batch'),dict):
        method=fixed(data['batch'].get('anchor_method'),{'human','experimental'})
        report['batch_anchor_method']=method
        if method!='human':report['status']='DIAGNOSTIC_WITH_WARNINGS'
    report['manual_used']=diagnostic.get('manualUsed') is True
    report['failure_stage']=fixed(failure.get('stage'),{'initial','detect','snapshot','record','scroll','seek_top','anchor','recover_gap','visual_revisit'}) if failure else None
    report['failure_type']=fixed(failure.get('name'),{'Error','TypeError','ReferenceError','DOMException','SecurityError','NotSupportedError','RangeError','SyntaxError','AbortError'}) if failure else None
    write(target/'diagnostico_privado.json',diagnostic)
    write(target/'conversa_local.json',{'version':data['version'],'source':data['source'],'messages':messages,'assets':assets,'audit':report})
    write(target/'diagnostico_compartilhavel.json',report);write(target/'scroll_compartilhavel.json',trace)
    shared=results/('RESULTADOS_CHATVAULT_V064_'+target.name+'.zip')
    with zipfile.ZipFile(shared,'w',zipfile.ZIP_DEFLATED) as z:
        for name in ('diagnostico_compartilhavel.json','scroll_compartilhavel.json'):z.write(target/name,name)
    return report,shared,target

def main():
    p=argparse.ArgumentParser();p.add_argument('capture',nargs='?');p.add_argument('--results',type=Path,default=ROOT/'RESULTADOS');a=p.parse_args()
    if a.capture:source=Path(a.capture)
    else:
        print('Selecione o JSON baixado pela extensao. Nenhum arquivo sera enviado pela rede.')
        try:
            import tkinter as tk
            from tkinter import filedialog
            r=tk.Tk();r.withdraw();r.attributes('-topmost',True);path=filedialog.askopenfilename(title='Selecione CHATVAULT_CAPTURA_*.json',filetypes=[('Captura JSON','*.json')]);r.destroy()
        except Exception:path=input('Caminho completo do JSON: ').strip().strip('"')
        if not path:return 2
        source=Path(path)
    try:report,shared,target=process(source,a.results)
    except Exception as e:print('FALHA:',type(e).__name__,str(e));return 1
    print(json.dumps(report,ensure_ascii=False,indent=2));print('\nZIP PARA ENVIAR APOS REVISAO:',shared);print('CONTEUDO PRIVADO LOCAL:',target)
    return 0 if report['messages'] else 2
if __name__=='__main__':sys.exit(main())
