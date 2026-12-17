import unittest,tempfile,hashlib,json,zipfile,base64
from pathlib import Path
from renderizar import build_html,render
PNG=base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2kAAAAASUVORK5CYII=')
def fixture(p):
 h=hashlib.sha256(PNG).hexdigest();(p/'image.png').write_bytes(PNG)
 a={'key':'a','role':'user','html':'<div data-accepted-prompt-id="a">Pergunta secreta <button><img data-cv-image="0" src="https://example.com/private"></button></div>','text':'Pergunta secreta','images':[{'capture':{'status':'ok','sha256':h}}]}
 b={'key':'b','role':'assistant','html':'<div data-dil-message-id="b"><p>Resposta original</p><span class="katex"><math display="block"><msup><mi>x</mi><mn>2</mn></msup></math><span aria-hidden="true">duplicate</span></span><table><tr><td>valor</td></tr></table><pre>assign a=b;</pre><script>alert(1)</script><img src="https://example.com/missing" data-cv-image="0"><svg width="1em" height="1em" viewBox="0 0 24 24"><path d="M0 0"/></svg></div>','text':'Resposta original','formulas':[{'latex':'x^2'}],'images':[{'capture':{'status':'not_loaded'}}]}
 return {'source':{'title':'SEGREDO_TESTE'},'messages':[a,b,dict(b,key='b2')],'assets':{h:{'file':'image.png','mime':'image/png'}},'audit':{'ordering_ambiguous':True}}
class RenderTests(unittest.TestCase):
 def test_html(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);doc,c=build_html(fixture(p),p);self.assertEqual(c['messages_rendered'],2);self.assertEqual(c['duplicates_removed'],1);self.assertEqual(c['mathml_rendered'],1);self.assertEqual(c['media_rendered'],1);self.assertEqual(c['media_missing'],1);self.assertEqual(c['tables'],1);self.assertEqual(c['code_blocks'],1);self.assertEqual(c['decorative_svg'],1);self.assertNotIn('alert(1)',doc);self.assertNotIn('https://example.com',doc);self.assertNotIn('duplicate',doc);self.assertNotIn('media_appended',c)
 def test_path_and_hash(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);d=fixture(p);next(iter(d['assets'].values()))['file']='../image.png';_,c=build_html(d,p);self.assertEqual(c['media_missing'],2)
 def test_pdf(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);src=p/'conversa_local.json';src.write_text(json.dumps(fixture(p)),encoding='utf-8');c,out,z=render(src,p/'out');self.assertGreater(c['pdf_pages'],0);self.assertEqual(c['broken_images'],0);self.assertEqual(c['blocked_network_requests'],0);self.assertEqual(c['math_elements'],1)
   import pymupdf as fitz
   with fitz.open(out/'Conversa.pdf') as pdf:self.assertIn('Resposta original',''.join(pg.get_text() for pg in pdf))
   with zipfile.ZipFile(z) as f:self.assertEqual(f.namelist(),['auditoria_renderizacao.json']);self.assertNotIn(b'SEGREDO_TESTE',f.read(f.namelist()[0]))
class FidelityTests(unittest.TestCase):
 def test_svg_contrast(self):
  from visual import svg_contrast
  raw=b'<svg xmlns="http://www.w3.org/2000/svg" style="color:rgb(237,237,237)"><text fill="currentColor">A</text></svg>'
  fixed,changed=svg_contrast(raw);self.assertTrue(changed);self.assertIn(b'#17232d',fixed);self.assertIn(b'currentColor',fixed)
  self.assertEqual(svg_contrast(fixed),(fixed,False))
 def test_graph_and_header(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);d={'messages':[{'role':'assistant','key':'a','html':'<div><table><tbody><tr><th>HEADER</th></tr><tr><td>abc</td></tr></tbody></table><div data-d-component="box" style="height:8px;background-color:var(--color-surface-tertiary);"><div data-d-component="box" style="height:8px;width:75%;background-color:#64748b;"></div></div><div data-d-component="box" style="background-image:url(https://example.com/x);position:fixed;">ABC</div></div>'}]};doc,c=build_html(d,p);self.assertIn('<thead>',doc);self.assertEqual(c['table_headers_reconstructed'],1);self.assertEqual(c['graphic_bar_nodes'],2);self.assertIn('width:75%',doc);self.assertNotIn('example.com/x',doc);self.assertNotIn('position:fixed',doc)
 def test_pdf_links_bookmarks_markdown_table(self):
  import pymupdf as fitz
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);d=fixture(p);d['messages'][1]['html']=d['messages'][1]['html'].replace('</div>','<a href="https://example.org/docs">Link público</a><a href="javascript:alert(9)">Bad link</a><table><tbody><tr><th>REPETIR CABECALHO</th></tr>'+''.join('<tr><td>Linha %03d conteúdo de teste</td></tr>'%i for i in range(100))+'</tbody></table></div>');d['messages']=d['messages'][:2];src=p/'conversa_local.json';src.write_text(json.dumps(d),encoding='utf-8');c,out,z=render(src,p/'out');self.assertEqual(c['pdf_bookmarks'],2);self.assertEqual(c['pdf_internal_links'],2);self.assertEqual(c['pdf_external_links'],1);self.assertEqual(c['links_unavailable'],1);self.assertEqual(c['broken_images'],0);self.assertEqual(c['blocked_network_requests'],0)
   with fitz.open(out/'Conversa.pdf') as pdf:
    self.assertGreaterEqual(sum('REPETIR CABECALHO' in pg.get_text() for pg in pdf),2);self.assertEqual(len(pdf.get_toc()),2)
   md=(out/'Conversa.md').read_text(encoding='utf-8');self.assertIn('midia/',md);self.assertIn('assign a=b;',md);self.assertIn('https://example.org/docs',md);self.assertIn('<math',md);self.assertNotIn('javascript:',md)
 def test_math_source_markdown(self):
  from visual import export_markdown
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);export_markdown('<html><body><math display="block"><semantics><mfrac><mi>x</mi><mi>y</mi></mfrac><annotation encoding="application/x-tex">\\frac{x}{y}</annotation></semantics></math></body></html>',p);self.assertIn('$$\n\\frac{x}{y}\n$$',(p/'Conversa.md').read_text(encoding='utf-8'))
 def test_svg_standalone_safety(self):
  from visual import safe_svg_file
  raw=b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"><script>alert(2)</script><foreignObject>unsafe</foreignObject><text style="fill:#222">safe</text><use href="https://example.org/a.svg#x"/></svg>'
  result=safe_svg_file(raw);self.assertIn(b'safe',result);self.assertNotIn(b'alert',result);self.assertNotIn(b'foreignObject',result);self.assertNotIn(b'https://example.org',result)
 def test_long_code_complex_math(self):
  import pymupdf as fitz
  with tempfile.TemporaryDirectory() as t:
   p=Path(t);code='begin\n'+'\n'.join('    assign SIGNAL_%03d = '%i+'A'*180+';' for i in range(40))+'\nend';d={'messages':[{'key':'a','role':'assistant','html':'<div><math display="block"><mfrac><msqrt><mi>x</mi></msqrt><msubsup><mi>y</mi><mn>0</mn><mn>2</mn></msubsup></mfrac><mtable><mtr><mtd><mn>1</mn></mtd><mtd><mn>2</mn></mtd></mtr></mtable></math><pre>'+code+'</pre></div>','formulas':[{'latex':'test'}]}]};src=p/'conversa_local.json';src.write_text(json.dumps(d),encoding='utf-8');c,out,z=render(src,p/'out');self.assertEqual(c['math_elements'],1);self.assertEqual(c['wide_elements'],0);self.assertGreater(c['pdf_pages'],2)
   with fitz.open(out/'Conversa.pdf') as pdf:
    alltext=''.join(pg.get_text() for pg in pdf);self.assertTrue(all('SIGNAL_%03d'%i in alltext for i in range(40)))
   self.assertIn(code,(out/'Conversa.md').read_text(encoding='utf-8'))
if __name__=='__main__':unittest.main()
