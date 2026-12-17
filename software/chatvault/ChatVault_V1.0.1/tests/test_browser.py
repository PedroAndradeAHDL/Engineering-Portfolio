import json, os, tempfile, unittest, hashlib
from pathlib import Path
from playwright.sync_api import sync_playwright
from processar import process
ROOT=Path(__file__).resolve().parents[1]
PNG='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2kAAAAASUVORK5CYII='
HTML='''<!doctype html><main><article data-testid="conversation-turn-1"><div data-message-author-role="user" data-message-id="a">Teste</div></article><article data-testid="conversation-turn-2"><div data-message-author-role="assistant" data-message-id="b"><div class="katex"><math><semantics><mi>x</mi><annotation encoding="application/x-tex">x^2</annotation></semantics></math></div><img src="data:image/png;base64,'''+PNG+'''"/><pre>assign a=b;</pre><table><tr><td>42</td></tr></table><canvas width="2" height="2"></canvas></div></article></main>'''
class Browser(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.pw=sync_playwright().start();opts={'headless':True,'args':['--no-sandbox']};exe=os.environ.get('CHATVAULT_CHROMIUM');
  if exe:opts['executable_path']=exe
  cls.browser=cls.pw.chromium.launch(**opts)
 @classmethod
 def tearDownClass(cls):cls.browser.close();cls.pw.stop()
 def capture(self,html,virtual=False,manual=False,shadow=False,confirm=True,fresh=True):
  with tempfile.TemporaryDirectory() as t:
   page=self.browser.new_page(accept_downloads=True,viewport={'width':1000,'height':700});page.set_content(html);page.expose_function('cvTestSha',lambda b:hashlib.sha256(bytes(b)).hexdigest());
   if virtual:page.evaluate('''()=>{const s=document.querySelector('main');const update=()=>{let idx=Math.max(0,Math.floor(s.scrollTop/180)-3), end=Math.min(30,idx+12);const c=document.querySelector('#items');c.innerHTML='';for(let i=idx;i<end;i++){let e=document.createElement('div');e.dataset.messageAuthorRole=i%2?'assistant':'user';e.dataset.messageId='m'+i;e.style.cssText=`position:absolute;top:${i*180}px;height:175px`;e.textContent='mensagem '+i;c.append(e);}};s.addEventListener('scroll',update);s.scrollTop=3000;update();}''')
   if shadow:page.evaluate("""()=>{const h=document.querySelector('#shadow');h.attachShadow({mode:'open'}).innerHTML='<div data-message-author-role="user" data-message-id="s1">Um</div><div data-message-author-role="assistant" data-message-id="s2">Dois</div>';}""")
   page.add_script_tag(content=(ROOT/'extensao/capture.js').read_text(encoding='utf-8').replace("if(location.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(location.hostname)||!/(?:^|\\/)c\\/[^/]+/.test(location.pathname))return;","").replace("function freshNavigation(){const n=performance.getEntriesByType('navigation')[0];","function freshNavigation(){return "+str(fresh).lower()+";const n=performance.getEntriesByType('navigation')[0];").replace("const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),x=>x.toString(16).padStart(2,'0')).join('');","const sha=async bytes=>window.cvTestSha(Array.from(new Uint8Array(bytes.buffer||bytes,bytes.byteOffset||0,bytes.byteLength)));"))
   if manual:
    panel=page.locator('#chatvault-panel-v02');panel.locator('summary').click();panel.locator('#pickUser').click();page.locator('.question p').click();panel.locator('#parent').click();panel.locator('#confirm').click();panel.locator('#pickAssistant').click();page.locator('.answer p').click();panel.locator('#parent').click();panel.locator('#confirm').click();panel.locator('#preview').click();self.assertIn('1 usuário / 1 assistente',panel.locator('#pickStatus').inner_text())
   page.locator('#chatvault-panel-v02 #start').click();page.wait_for_function("(()=>{const p=document.querySelector('#chatvault-panel-v02').shadowRoot;return !p.querySelector('#save').disabled||!p.querySelector('#anchorConfirm').hidden;})()",timeout=45000)
   panel=page.locator('#chatvault-panel-v02');
   if panel.locator('#anchorConfirm').is_visible():
    if confirm:panel.locator('#anchorConfirm').click()
    else:panel.locator('#stop').click()
   page.wait_for_function("!document.querySelector('#chatvault-panel-v02').shadowRoot.querySelector('#save').disabled",timeout=90000)
   with page.expect_download() as d:page.locator('#chatvault-panel-v02 #save').click()
   f=Path(t)/'capture.json';d.value.save_as(f);data=json.loads(f.read_text(encoding='utf-8'));r,_,_=process(f,Path(t)/'results');page.close();return data,r
 def test_content_and_download(self):
  d,r=self.capture(HTML);self.assertEqual(r['messages'],2);self.assertEqual(r['math']['latex'],1);self.assertEqual(r['image_capture'],{'ok':1});self.assertEqual(r['canvas_capture'],{'ok':1});self.assertEqual(r['element_counts']['tables'],1);self.assertEqual(r['element_counts']['code'],1);self.assertTrue(all(r['boundary_reached'].values()))
 def test_virtualized(self):
  d,r=self.capture('<main style="height:650px;overflow:auto;position:relative"><div id="items" style="height:5400px;position:relative"></div></main>',True);self.assertEqual(r['messages'],30);self.assertLess(r['max_dom_messages'],30);self.assertFalse(r['ordering_cycle']);self.assertFalse(r['ordering_ambiguous']);self.assertTrue(all(r['boundary_reached'].values()))
 def test_outside_main(self):
  d,r=self.capture('<main>placeholder</main><section><div data-message-author-role="user" data-message-id="a">fora do main</div></section>');self.assertEqual(r['messages'],0);self.assertEqual(r['probe']['initialProbe']['role'],1)
 def test_turn_role(self):
  d,r=self.capture('<main><section data-turn="user">pergunta</section><section data-turn="assistant">resposta</section></main>');self.assertEqual(r['messages'],2);self.assertEqual(r['roles'],{'user':1,'assistant':1})
 def test_manual_picker(self):
  d,r=self.capture('<main><div class="question"><p>pergunta</p></div><div class="answer"><p>resposta</p><pre>código</pre></div></main>',manual=True);self.assertEqual(r['messages'],2);self.assertEqual(r['roles'],{'user':1,'assistant':1});self.assertEqual(r['element_counts']['code'],1);self.assertTrue(r['manual_used']);self.assertEqual(d['trace'][0]['selector'],'manual')
 def test_open_shadow(self):
  d,r=self.capture('<main><div id="shadow"></div></main>',shadow=True);self.assertEqual(r['messages'],2);self.assertEqual(r['probe']['initialProbe']['shadow_role'],2)
 def test_native_ids(self):
  d,r=self.capture('<main><div class="group/user-message" data-accepted-prompt-id="u1">pergunta</div><div data-dil-message-id="a1" data-dil-response="">resposta</div></main>');self.assertEqual(r["roles"],{"user":1,"assistant":1});self.assertEqual(r["identities"],{"id":2});self.assertEqual(d["trace"][0]["selector"],"native")
 def test_two_mains_hidden(self):
  d,r=self.capture('<main style="display:none"><div data-message-author-role="assistant" data-message-id="old">OUTRO CHAT</div></main><main><div data-message-author-role="user" data-message-id="new">CHAT ATUAL</div></main>');self.assertEqual(r['messages'],1);self.assertEqual(d['messages'][0]['id'],'new');self.assertEqual(r['scope_status'],'ANCHORED');self.assertEqual(r['probe']['initialProbe']['visible_main'],1)
 def test_two_mains_visible(self):
  d,r=self.capture('<main><div data-message-author-role="user" data-message-id="old">OUTRO CHAT</div></main><main><div data-message-author-role="user" data-message-id="new">CHAT ATUAL</div></main>');self.assertEqual(r['messages'],0);self.assertEqual(r['errors'],['ambiguous_scope']);self.assertEqual(r['scope_status'],'VIOLATION')
 def test_two_mains_offscreen(self):
  d,r=self.capture('<main style="position:absolute;left:-2000px;width:500px"><div data-message-author-role="user" data-message-id="old">OUTRO CHAT</div></main><main><div data-message-author-role="user" data-message-id="new">CHAT ATUAL</div></main>');self.assertEqual(r['messages'],1);self.assertEqual(d['messages'][0]['id'],'new')
 def test_reload_required(self):
  d,r=self.capture(HTML,fresh=False);self.assertEqual(r['messages'],0);self.assertEqual(r['errors'],['reload_required'])
 def test_anchor_rejected(self):
  d,r=self.capture(HTML,confirm=False);self.assertEqual(r['messages'],0);self.assertFalse(r['sequence_evidence']['anchor_confirmed']);self.assertEqual(r['errors'],['stopped_before_anchor'])
 def test_chain_evidence(self):
  d,r=self.capture(HTML);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertTrue(r['sequence_evidence']['anchors_match']);self.assertEqual(r['sequence_evidence']['observed_messages'],2);self.assertTrue(all(t['direction']==1 for t in d['trace']))
 def test_empty(self):
  d,r=self.capture('<main>vazio</main>');self.assertEqual(r['status'],'NO_MESSAGES');self.assertEqual(r['errors'],['no_messages']);self.assertEqual(r['failure_stage'],'detect')
if __name__=='__main__':unittest.main()
