"""Synthetic regression cases for discovery, transient blank windows and crop diagnosis."""
import tempfile, unittest, os, json, hashlib
from pathlib import Path
from playwright.sync_api import sync_playwright
from processar import process
ROOT=Path(__file__).resolve().parents[1]
class Adaptive(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.pw=sync_playwright().start();opts={'headless':True,'args':['--no-sandbox']};exe=os.environ.get('CHATVAULT_CHROMIUM')
  if exe:opts['executable_path']=exe
  cls.browser=cls.pw.chromium.launch(**opts)
 @classmethod
 def tearDownClass(cls):cls.browser.close();cls.pw.stop()
 def run_case(self,html,setup='',before_confirm=None,visual=False,force_fail=False):
  with tempfile.TemporaryDirectory() as t:
   page=self.browser.new_page(accept_downloads=True,viewport={'width':1000,'height':700});page.set_content(html)
   page.expose_function('cvTestSha',lambda b:hashlib.sha256(bytes(b)).hexdigest())
   if setup:page.evaluate(setup)
   source=(ROOT/'extensao/capture.js').read_text(encoding='utf-8').replace("if(location.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(location.hostname)||!/(?:^|\\/)c\\/[^/]+/.test(location.pathname))return;",'').replace('function freshNavigation(){const n=', 'function freshNavigation(){return true;const n=').replace("const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),x=>x.toString(16).padStart(2,'0')).join('');","const sha=async bytes=>window.cvTestSha(Array.from(new Uint8Array(bytes.buffer||bytes,bytes.byteOffset||0,bytes.byteLength)));")
   if force_fail:source=source.replace('async function fetchImage(src,limit){','async function fetchImage(src,limit){throw Error("synthetic CORS");').replace('function imageCanvas(x){','function imageCanvas(x){throw Error("synthetic taint");')
   page.add_script_tag(content=source);panel=page.locator('#chatvault-panel-v02');page.bring_to_front()
   if visual:panel.locator('#visual').check()
   panel.locator('#start').click();panel.locator('#anchorConfirm').wait_for(state='visible',timeout=25000)
   if before_confirm:before_confirm(page,panel)
   panel.locator('#anchorConfirm').click()
   page.wait_for_function("!document.querySelector('#chatvault-panel-v02').shadowRoot.querySelector('#save').disabled",timeout=120000)
   with page.expect_download() as d:panel.locator('#save').click()
   f=Path(t)/'capture.json';d.value.save_as(f);raw=json.loads(f.read_text(encoding='utf-8'));r,_,_=process(f,Path(t)/'results');page.close();return raw,r
 def test_continue_seek_no_restart(self):
  def continue_seek(page,panel):
   self.assertIn('provisória',panel.locator('#anchorPreview').inner_text())
   page.evaluate("()=>{const x=document.createElement('div');x.dataset.messageAuthorRole='user';x.dataset.messageId='real';x.textContent='Primeira real';document.querySelector('main').prepend(x);}")
   panel.locator('#anchorContinue').click();panel.locator('#anchorConfirm').wait_for(state='hidden');panel.locator('#anchorConfirm').wait_for(state='visible',timeout=25000);self.assertIn('Primeira real',panel.locator('#anchorPreview').inner_text())
  raw,r=self.run_case('<main><div data-message-author-role="user" data-message-id="provisional">Mensagem provisória</div></main>',before_confirm=continue_seek)
  self.assertEqual([m['id'] for m in raw['messages']],['real','provisional']);self.assertEqual(r['adaptive_capture']['seekPasses'],2);self.assertEqual(r['sequence_status'],'UNVERIFIED');self.assertIn('missing_interlocutor',raw['errors'])
 def test_transient_empty_recovered(self):
  html='<main style="height:650px;overflow:auto;position:relative"><div id="items" style="height:3600px;position:relative"></div></main>'
  setup='''()=>{const s=document.querySelector('main'),c=document.querySelector('#items');let blank=false,used=false;function update(){if(blank)return;let start=Math.max(0,Math.floor(s.scrollTop/180)-2),end=Math.min(20,start+9);c.innerHTML='';for(let i=start;i<end;i++){let e=document.createElement('div');e.dataset.messageAuthorRole=i%2?'assistant':'user';e.dataset.messageId='m'+i;e.style.cssText=`position:absolute;top:${i*180}px;height:175px`;e.textContent='mensagem '+i;c.append(e);}}s.addEventListener('scroll',()=>{if(s.scrollTop>300&&!used){used=true;blank=true;c.innerHTML='';setTimeout(()=>{blank=false;update();},1100);}else update();});update();}'''
  raw,r=self.run_case(html,setup);self.assertEqual(r['messages'],20);self.assertGreaterEqual(r['adaptive_capture']['gapRecoveries'],1);self.assertGreaterEqual(r['adaptive_capture']['emptyRetries'],1);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
 def test_crop_reason_reported(self):
  png='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2kAAAAASUVORK5CYII='
  html='<main><div data-message-author-role="user" data-message-id="a">Pergunta</div><div data-message-author-role="assistant" data-message-id="b"><img style="width:64px;height:64px" src="data:image/png;base64,'+png+'"></div></main>'
  raw,r=self.run_case(html,"()=>{window.chrome=window.chrome||{};window.chrome.runtime={sendMessage:async()=>({ok:false,reason:'permission_denied'})};}",visual=True,force_fail=True)
  self.assertGreater(r['visual_fallback']['attempts'],0);self.assertEqual(r['visual_fallback']['unique_successes'],0);self.assertGreater(r['visual_fallback']['rejection_reasons'].get('permission_denied',0),0)
 def test_backtrack_reduces_stride(self):
  html='<main style="height:650px;overflow:auto;position:relative"><div id="items" style="height:2160px;position:relative"></div></main>'
  setup='''()=>{const s=document.querySelector('main'),c=document.querySelector('#items');let phase=0;function update(){if(phase===1)return;let start=Math.max(0,Math.floor(s.scrollTop/180)-2),end=Math.min(12,start+9);c.innerHTML='';for(let i=start;i<end;i++){let e=document.createElement('div');e.dataset.messageAuthorRole=i%2?'assistant':'user';e.dataset.messageId='m'+i;e.style.cssText=`position:absolute;top:${i*180}px;height:175px`;e.textContent='mensagem '+i;c.append(e);}}s.addEventListener('scroll',()=>{if(phase===0&&s.scrollTop>300){phase=1;c.innerHTML='';}else if(phase===1&&s.scrollTop<100){phase=2;update();}else update();});update();}'''
  raw,r=self.run_case(html,setup);self.assertEqual(r['messages'],12);self.assertGreaterEqual(r['adaptive_capture']['gapAttempts'],1);self.assertGreaterEqual(r['adaptive_capture']['gapRecoveries'],1);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
