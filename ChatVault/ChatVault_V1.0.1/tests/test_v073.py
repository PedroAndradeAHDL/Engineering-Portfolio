import json,tempfile,unittest,zipfile
from pathlib import Path
from test_v06 import observed
from exportar_lote import inspect, route_project
from processar import process, media_role_audit

PROJECT='https://chatgpt.com/g/g-p-0123456789abcdef0123456789abcdef-gpu/c/abc'
class V073(unittest.TestCase):
 def test_project_route_and_manual_override(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t)/'capture.json';d=observed();d['source']['url']=PROJECT;d['batch']={'project':'','anchor_method':'human'}
   p.write_text(json.dumps(d),encoding='utf-8');self.assertEqual(inspect(p)[2],'gpu_01234567')
   d['batch']['project']='Meu projeto';p.write_text(json.dumps(d),encoding='utf-8');self.assertEqual(inspect(p)[2],'Meu projeto')
 def test_project_route_not_custom_gpt(self):
  self.assertEqual(route_project('https://chatgpt.com/g/g-custom/c/abc'),'Sem_projeto');self.assertEqual(route_project('https://chatgpt.com/c/abc'),'Sem_projeto');self.assertEqual(route_project(PROJECT+'?model=auto#bottom'),'gpu_01234567');self.assertRaises(ValueError,route_project,'https://example.com/c/abc')
 def test_media_role_counts_and_privacy(self):
  with tempfile.TemporaryDirectory() as t:
   root=Path(t);p=root/'capture.json';d=observed();d['messages'][1]['images']=d['messages'][0]['images'];d['messages'][0]['html']='<div><span aria-label="Open SEGREDO_TESTE.png">file</span><span aria-label="Open private.zip">ZIP</span></div>';d['messages'][0]['images']=[];d['messages'][0]['canvas_captures']=[];p.write_text(json.dumps(d),encoding='utf-8');r,z,_=process(p,root/'results');a=r['media_by_role']['assistant'];self.assertEqual(a['image_file_labels'],1);self.assertEqual(a['messages_with_file_labels_without_inline_media'],1);self.assertEqual(a['image_references'],0);self.assertEqual(a['image_recovered'],0);self.assertEqual(r['media_by_role']['user']['image_recovered'],1)
   with zipfile.ZipFile(z) as f:self.assertNotIn(b'SEGREDO_TESTE',f.read('diagnostico_compartilhavel.json'));self.assertNotIn(b'private.zip',f.read('diagnostico_compartilhavel.json'))
 def test_media_labels_not_counted_as_images(self):
  m={'role':'assistant','html':'<span aria-label="Open output PNG"></span>','images':[{'capture':{'status':'unavailable_or_cors'}},{'decorative':True,'capture':{'status':'decorative'}}],'canvas_captures':[{'status':'ok'}]};r=media_role_audit([m])['assistant'];self.assertEqual(r['image_references'],1);self.assertEqual(r['image_unavailable'],1);self.assertEqual(r['canvas_recovered'],1);self.assertEqual(r['image_file_labels'],1);self.assertEqual(r['messages_with_file_labels_without_inline_media'],0)
