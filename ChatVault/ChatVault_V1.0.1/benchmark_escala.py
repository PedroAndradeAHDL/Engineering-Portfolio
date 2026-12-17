import sys,json,time,tempfile
try:
 import resource
except ImportError:
 resource=None
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from exportar_completo import export
with tempfile.TemporaryDirectory() as t:
 p=Path(t);n=int(sys.argv[1]) if len(sys.argv)>1 else 1000;messages=[]
 if not 1<=n<=10000:raise ValueError('Quantidade permitida: 1 a 10000 mensagens sinteticas')
 for i in range(n):
  text=f'MENSAGEM_{i:04d} — conteúdo de teste em português, preservação textual e ordem.'
  messages.append({'key':f'id:m{i}','id':f'm{i}','role':'user' if i%2==0 else 'assistant','text':text,'html':f'<p>{text}</p>','formulas':[],'images':[],'counts':{},'turn':i})
 d={'schema':'chatvault.capture','version':'0.5.0','source':{'title':'Teste sintetico 1000','url':'https://chatgpt.com/c/teste'},'messages':messages,'edges':[[f'id:m{i}',f'id:m{i+1}'] for i in range(n-1)],'assets':[],'trace':[],'boundaries':{'top':True,'bottom':True},'stopped':False,'errors':[],'collisions':0,'changes':0,'diagnostic':{'scopeLocked':True,'scopeViolation':False}}
 src=p/'cap.json';src.write_text(json.dumps(d),encoding='utf-8');ts=time.perf_counter();c,out,z=export(src,p/'results');elapsed=time.perf_counter()-ts
 import pymupdf as f
 with f.open(out/'Conversa.pdf') as pdf:
  text='\n'.join(pg.get_text() for pg in pdf);count=sum(f'MENSAGEM_{i:04d}' in text for i in range(n));assert count==n;assert c['pdf_bookmarks']==n;assert c['pdf_internal_links']==n
 report={'synthetic_messages':n,'messages_found_in_pdf':count,'bookmarks':c['pdf_bookmarks'],'internal_links':c['pdf_internal_links'],'pages':c['pdf_pages'],'pdf_bytes':c['pdf_size_bytes'],'wall_seconds':round(elapsed,2),'python_peak_rss_mib_linux':round(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss/1024,2) if resource and sys.platform.startswith('linux') else None,'browser_memory_not_measured':True,'browser_capture_not_tested_at_this_scale':True}
 print(json.dumps(report,indent=2));(Path(__file__).resolve().parent/'RESULTADO_ESCALA_LOCAL.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
