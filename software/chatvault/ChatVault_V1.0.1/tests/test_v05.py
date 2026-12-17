import tempfile,json,unittest,zipfile
from pathlib import Path
from renderizar import build_html,render
from exportar_completo import export
from test_processor import fixture

class V05(unittest.TestCase):
 def test_chart_normal_flow(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);data={'messages':[{'role':'assistant','key':'a','html':'<div><p>ANTES</p><div data-w-component="chart" style="height:100%;width:100%"><div style="height:0px;width:0px;overflow:visible"><div class="recharts-wrapper"><svg class="recharts-surface" width="752" height="432" viewBox="0 0 752 432"><rect width="752" height="432" fill="#eee"/><text x="30" y="400">GRAFICO FINAL</text></svg></div></div></div><p>DEPOIS</p></div>'}]};doc,c=build_html(data,p);self.assertEqual(c['charts_reflowed'],1);self.assertNotIn('style="height:0px',doc);src=p/'conversa_local.json';src.write_text(json.dumps(data),encoding='utf-8');c,out,_=render(src,p/'out');self.assertEqual(c['wide_elements'],0)
   import pymupdf
   with pymupdf.open(out/'Conversa.pdf') as pdf:
    found={}
    for pg in pdf:
     for text in ('ANTES','GRAFICO FINAL','DEPOIS'):
      hits=pg.search_for(text)
      if hits:found[text]=(pg.number,hits[0].y0,hits[0].y1)
    self.assertEqual(len(found),3);self.assertLess((found['ANTES'][0],found['ANTES'][2]),(found['GRAFICO FINAL'][0],found['GRAFICO FINAL'][1]));self.assertLess((found['GRAFICO FINAL'][0],found['GRAFICO FINAL'][2]),(found['DEPOIS'][0],found['DEPOIS'][1]))
 def test_combined_export(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);d=fixture();d['version']='0.5.0';d['diagnostic']={'scopeLocked':True,'scopeViolation':False};d['assets']=[];d['messages'][0]['images']=[];d['messages'][0]['formulas']=[];src=p/'capture.json';src.write_text(json.dumps(d),encoding='utf-8');c,out,z=export(src,p/'results');self.assertEqual(c['scope_status'],'LOCKED');self.assertTrue((out/'Conversa.pdf').exists());self.assertTrue((out/'Conversa.md').exists());self.assertTrue((out/'Conversa.html').exists());
   with zipfile.ZipFile(z) as f:self.assertEqual(set(f.namelist()),{'auditoria_renderizacao.json','diagnostico_compartilhavel.json','scroll_compartilhavel.json'});self.assertNotIn(b'SEGREDO_TESTE',b''.join(f.read(n) for n in f.namelist()))
 def test_scope_violation(self):
  from processar import process
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);d=fixture();d['version']='0.5.0';d['diagnostic']={'scopeLocked':True,'scopeViolation':True};d['errors']=['scope_changed'];src=p/'capture.json';src.write_text(json.dumps(d),encoding='utf-8');r,_,_=process(src,p/'results');self.assertEqual(r['scope_status'],'VIOLATION');self.assertEqual(r['status'],'DIAGNOSTIC_WITH_WARNINGS');self.assertEqual(r['errors'],['scope_changed'])
