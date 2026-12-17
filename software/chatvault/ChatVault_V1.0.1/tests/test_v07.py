import json, tempfile, unittest, zipfile
from pathlib import Path
from test_v06 import observed
from exportar_lote import run_batch,identity,slug
from processar import process
from renderizar import build_html

class BatchTests(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.p=Path(self.tmp.name);self.root=self.p/'lib';self.calls=0
 def tearDown(self):self.tmp.cleanup()
 def capture(self,name='a',cid='chat1',text='original',method='human'):
  d=observed();d['version']='0.6.4';d['source']={'url':'https://chatgpt.com/c/'+cid,'title':'SEGREDO_TESTE'};d['messages'][0]['text']=text;d['batch']={'anchor_method':method,'project':'Projeto Teste'};p=self.p/(name+'.json');p.write_text(json.dumps(d),encoding='utf-8');return p
 def fake(self,path,folder):
  self.calls+=1;r,_,target=process(path,folder);out=target/'out';out.mkdir();
  for n in ('Conversa.pdf','Conversa.html','Conversa.md','auditoria_renderizacao.json'):(out/n).write_text('ok',encoding='utf-8')
  return {'status':'RENDERED_NOT_CERTIFIED','pdf_pages':1},out,None
 def test_dedup_and_updates(self):
  a=self.capture();b=self.capture('b');c=self.capture('c',text='new');r,z=run_batch([a,b,c],self.root,self.fake);self.assertEqual(r['counts'],{'exported':2,'skipped':1});self.assertEqual(self.calls,2);r,_=run_batch([a,c],self.root,self.fake);self.assertEqual(r['counts'],{'skipped':2});self.assertEqual(self.calls,2)
  with zipfile.ZipFile(z) as f:raw=f.read('relatorio_lote.json');self.assertNotIn(b'SEGREDO_TESTE',raw);self.assertNotIn(b'chat1',raw);self.assertNotIn(b'Projeto Teste',raw)
 def check_resume_failure(self, alias=False):
  a=self.capture();b=self.capture('b','chat2')
  if alias:
   (self.p/'alias').mkdir();b=self.p/'alias'/'..'/'b.json'
   self.assertNotEqual(b,b.resolve())
  calls=[]
  def def_fail(p,f):
   calls.append(p.name)
   # run_batch resolves paths; compare file identity, not path spelling.
   if p.samefile(b):raise RuntimeError('private')
   return self.fake(p,f)
  r,z=run_batch([a,b],self.root,def_fail)
  self.assertEqual(calls,['a.json','b.json'])
  self.assertEqual(r['counts'],{'exported':1,'failed':1})
  self.assertEqual(self.calls,1)
  catalog=self.root/'catalogo_conversas.json'
  db=json.loads(catalog.read_text(encoding='utf-8'))
  by_id={e['conversation_id']:e for e in db['entries'].values()}
  self.assertEqual(by_id['chat1']['state'],'exported')
  self.assertEqual(by_id['chat2']['state'],'failed')
  with zipfile.ZipFile(z) as f:self.assertNotIn(b'private',f.read('relatorio_lote.json'))
  r,_=run_batch([a,b],self.root,self.fake)
  self.assertEqual(r['counts'],{'skipped':1,'exported':1})
  self.assertEqual(self.calls,2)
  db=json.loads(catalog.read_text(encoding='utf-8'))
  by_id={e['conversation_id']:e for e in db['entries'].values()}
  self.assertEqual(by_id['chat1']['attempts'],1)
  self.assertEqual(by_id['chat2']['attempts'],2)
  self.assertEqual(by_id['chat2']['state'],'exported')
 def test_resume_failure(self):
  self.check_resume_failure()
 def test_resume_failure_alias(self):
  self.check_resume_failure(alias=True)
 def test_experimental_warning(self):
  a=self.capture(method='experimental');r,_,target=process(a,self.p/'results');self.assertEqual(r['batch_anchor_method'],'experimental');self.assertEqual(r['status'],'DIAGNOSTIC_WITH_WARNINGS');h,_=build_html(json.loads((target/'conversa_local.json').read_text(encoding='utf-8')),target);self.assertIn('Início inferido experimentalmente',h);r,_=run_batch([a],self.root,self.fake);self.assertEqual(r['counts'],{'warnings':1})
 def test_paths(self):
  self.assertEqual(identity('https://chatgpt.com/g/g-abc/c/abc'), 'abc');self.assertRaises(ValueError,identity,'https://chatgpt.com.evil.org/c/abc');self.assertNotIn('/',slug('../../a'));self.assertEqual(slug('CON'),'_CON')
 def test_missing_output_rebuilt(self):
  a=self.capture();run_batch([a],self.root,self.fake);db=json.loads((self.root/'catalogo_conversas.json').read_text(encoding='utf-8'));entry=next(iter(db['entries'].values()));(self.root/entry['output']/'Conversa.pdf').unlink();r,_=run_batch([a],self.root,self.fake);self.assertEqual(r['counts'],{'exported':1});self.assertEqual(self.calls,2)
 def test_navigation_metrics_privacy(self):
  a=self.capture();d=json.loads(a.read_text(encoding='utf-8'));d['diagnostic']['navigationStats']={'accepted_url_changes':2,'rejected_url_changes':0,'private_url':'https://secret.example/private'};a.write_text(json.dumps(d),encoding='utf-8');r,z,_=process(a,self.p/'results');self.assertEqual(r['navigation_validation'],{'accepted_url_changes':2,'rejected_url_changes':0});self.assertNotIn('secret.example',str(r));
  with zipfile.ZipFile(z) as f:self.assertNotIn(b'secret.example',f.read('diagnostico_compartilhavel.json'))
