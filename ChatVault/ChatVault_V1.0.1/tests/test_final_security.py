import base64, hashlib, json, tempfile, unittest
from pathlib import Path
from bs4 import BeautifulSoup
from integridade import safe_path,check_manifest,seal_export,audit_export,audit_library,compare,check_records
from exportar_lote import run_batch,output_exists
from processar import process
from renderizar import render,build_html
from security_check import review
from test_processor import fixture
from test_v06 import observed
ROOT=Path(__file__).resolve().parents[1]
class Security(unittest.TestCase):
 def setUp(self):self.t=tempfile.TemporaryDirectory();self.p=Path(self.t.name)
 def tearDown(self):self.t.cleanup()
 def write(self,n,d):p=self.p/n;p.write_text(json.dumps(d),encoding='utf-8');return p
 def test_permissions(self):self.assertEqual(review(ROOT)['issues'],[])
 def test_paths(self):
  for bad in ('../x','/etc/passwd','C:/x','a/../b','a\\b','a//b','a:b'):
   with self.subTest(bad=bad):self.assertRaises(ValueError,safe_path,self.p,bad)
  try:(self.p/'link').symlink_to(ROOT,target_is_directory=True)
  except OSError:return
  self.assertRaises(ValueError,safe_path,self.p,'link/processar.py')
 def test_integrity_tamper(self):
  out=self.p/'out';out.mkdir()
  for n in ('Conversa.pdf','Conversa.html','Conversa.md','auditoria_renderizacao.json'):(out/n).write_bytes(b'original')
  src=self.write('conversa_local.json',{'messages':[]});seal_export(out,src);self.assertEqual(check_manifest(out),[])
  (out/'Conversa.pdf').write_bytes(b'changed!');self.assertIn('hash_mismatch',check_manifest(out));self.assertFalse(output_exists(self.p,{'output':'out'}));(out/'Conversa.pdf').unlink();self.assertIn('missing_file',check_manifest(out));(out/'Conversa.pdf').write_bytes(b'original');(out/'MANIFEST_EXPORTACAO_SHA256.json').unlink();self.assertFalse(output_exists(self.p,{'output':'out','manifest_required':True}))
 def test_manifest_traversal(self):
  self.assertEqual(check_records(self.p,{'../private':{'sha256':'a'*64,'bytes':1}}),['unsafe_path_or_record'])
 def test_active_svg_and_markdown(self):
  raw=b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"><script>alert(2)</script><text style="fill:#222;background:url(//evil.test/a)">VISUAL</text><use href="//evil.test/a"/></svg>'
  h=hashlib.sha256(raw).hexdigest();d=fixture();d['assets']=[{'sha256':h,'mime':'image/svg+xml','bytes':len(raw),'data':base64.b64encode(raw).decode()}];m=d['messages'][0];m['images'][0]['capture']['sha256']=h;m['html']='<p>&lt;script&gt;alert(9)&lt;/script&gt;</p><img src="x"><script>BAD</script><iframe src="https://evil.test/"></iframe><a href="javascript:alert(1)">evil</a>';m['formulas']=[]
  _,_,target=process(self.write('capture.json',d),self.p/'result');data=json.loads((target/'conversa_local.json').read_text(encoding='utf-8'));self.assertTrue(data['assets'][h]['file'].endswith('.svg.raw'))
  html,_=build_html(data,target);s=BeautifulSoup(html,'html.parser');self.assertFalse(s.find(['script','iframe']));self.assertNotIn('javascript:',html);svg=base64.b64decode(s.img['src'].split(',',1)[1]);self.assertIn(b'VISUAL',svg);self.assertNotIn(b'alert',svg);self.assertNotIn(b'evil.test',svg)
  from visual import export_markdown
  out=self.p/'md';out.mkdir();export_markdown(html,out);text=(out/'Conversa.md').read_text(encoding='utf-8');self.assertNotIn('<script>',text);self.assertIn('&lt;script&gt;',text)
 def test_real_pdf_audit(self):
  d=observed();d['assets']=[];d['messages'][0]['images']=[];d['messages'][0]['formulas']=[];d['version']='0.6.4';d['batch']={'anchor_method':'human'};_,_,target=process(self.write('capture.json',d),self.p/'result');_,out,_=render(target/'conversa_local.json');r=audit_export(out);self.assertEqual(r['status'],'PASS_LOCAL',r);self.assertEqual(r['counts']['html_messages'],2);self.assertEqual(r['counts']['pdf_bookmarks'],2);(out/'Conversa.md').write_text('corrompido',encoding='utf-8');self.assertEqual(audit_export(out)['status'],'FAIL')
 def test_literal_markdown_links(self):
  from visual import export_markdown
  out=self.p/'md';out.mkdir();export_markdown('<html><body><p>[literal](javascript:evil)</p></body></html>',out);self.assertIn(r'\[literal\](javascript:evil)',(out/'Conversa.md').read_text(encoding='utf-8'))
 def test_missing_media_warning(self):
  d=observed();d['assets']=[];d['messages'][0]['formulas']=[];_,_,target=process(self.write('capture.json',d),self.p/'result');_,out,_=render(target/'conversa_local.json');r=audit_export(out);self.assertEqual(r['status'],'WARN',r);self.assertIn('missing_media',r['warnings'])
 def test_compare(self):
  a=observed();b=observed();b['messages'][0]['text']='mudou';b['messages'].pop();r=compare(self.write('a.json',a),self.write('b.json',b));self.assertEqual(r['only_first'],1);self.assertEqual(r['text_changes'],1)
 def test_lock(self):
  (self.p/'.chatvault.lock').write_bytes(b'');self.assertRaises(RuntimeError,run_batch,[],self.p)
 def test_catalog_escape(self):
  self.write('catalogo_conversas.json',{'entries':{'x':{'state':'exported','output':'../outside'}}});self.assertIn('catalog_invalid',audit_library(self.p)['catalog_issues'])
if __name__=='__main__':unittest.main()
