"""Synthetic external image transport and isolated surface tests; no live account/network."""
import base64,hashlib,json,os,tempfile,unittest
from pathlib import Path
from playwright.sync_api import sync_playwright
from processar import process
ROOT=Path(__file__).resolve().parents[1]
SRC='https://images.openai.com/chatvault-test.png'
class External(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.pw=sync_playwright().start();opts={'headless':True,'args':['--no-sandbox']};exe=os.environ.get('CHATVAULT_CHROMIUM')
  if exe:opts['executable_path']=exe
  cls.browser=cls.pw.chromium.launch(**opts)
 @classmethod
 def tearDownClass(cls):cls.browser.close();cls.pw.stop()
 def run_external(self,direct):
  with tempfile.TemporaryDirectory() as t:
   page=self.browser.new_page(accept_downloads=True,viewport={'width':1000,'height':700})
   png=page.evaluate("()=>{const c=document.createElement('canvas');c.width=80;c.height=80;const g=c.getContext('2d');g.fillStyle='#336699';g.fillRect(0,0,80,80);return c.toDataURL().split(',')[1];}")
   page.route(SRC,lambda route:route.fulfill(status=200,content_type='image/png',body=base64.b64decode(png)))
   page.set_content('<main><div data-message-author-role="user" data-message-id="a">A</div><div data-message-author-role="assistant" data-message-id="b"><div style="position:relative;width:80px;height:80px"><img id="source" style="width:80px;height:80px" src="'+SRC+'"><div style="position:absolute;inset:0;background:red"></div></div></div></main>');page.wait_for_function("document.querySelector('#source').naturalWidth===80",timeout=8000)
   page.expose_function('cvTestSha',lambda b:hashlib.sha256(bytes(b)).hexdigest());page.evaluate('''([png,direct])=>{window.chrome=window.chrome||{};window.requests=[];chrome.runtime={sendMessage:async req=>{requests.push(req.kind);if(req.kind==='cv064_fetch')return direct?{ok:true,data:'data:image/png;base64,'+png}:{ok:false,reason:'permission_denied'};const hit=document.elementFromPoint(req.rect.x+req.rect.width/2,req.rect.y+req.rect.height/2);if(!hit?.shadowRoot?.querySelector('img'))return {ok:false,reason:'occluded'};return {ok:true,data:'data:image/png;base64,'+png};}};}''',[png,direct])
   source=(ROOT/'extensao/capture.js').read_text(encoding='utf-8').replace("if(location.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(location.hostname)||!/(?:^|\\/)c\\/[^/]+/.test(location.pathname))return;",'').replace('function freshNavigation(){const n=','function freshNavigation(){return true;const n=').replace("const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),x=>x.toString(16).padStart(2,'0')).join('');","const sha=async bytes=>window.cvTestSha(Array.from(new Uint8Array(bytes.buffer||bytes,bytes.byteOffset||0,bytes.byteLength)));").replace('async function fetchImage(src,limit){','async function fetchImage(src,limit){throw Error("synthetic CORS");').replace('function imageCanvas(x){','function imageCanvas(x){throw Error("synthetic taint");')
   page.add_script_tag(content=source);panel=page.locator('#chatvault-panel-v02');page.bring_to_front();panel.locator('#visual').check();panel.locator('#start').click();panel.locator('#anchorConfirm').wait_for(state='visible',timeout=25000);panel.locator('#anchorConfirm').click();page.wait_for_function("!document.querySelector('#chatvault-panel-v02').shadowRoot.querySelector('#save').disabled",timeout=60000)
   with page.expect_download() as d:panel.locator('#save').click()
   f=Path(t)/'capture.json';d.value.save_as(f);raw=json.loads(f.read_text(encoding='utf-8'));r,_,_=process(f,Path(t)/'results');self.assertEqual([m['id'] for m in raw['messages']],['a','b']);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertEqual(page.evaluate("[...document.body.children].filter(e=>e.shadowRoot?.querySelector('img')).length"),0);self.assertEqual(page.locator('#source').count(),1);page.close();return r
 def test_direct_download(self):
  r=self.run_external(True);self.assertEqual(r['capture_methods'],{'extension_fetch':1});self.assertEqual(r['external_recovery']['direct_successes'],1)
 def test_isolated_fallback(self):
  r=self.run_external(False);self.assertEqual(r['capture_methods'],{'isolated_crop':1});self.assertEqual(r['external_recovery']['isolated_successes'],1)
 def test_worker_allowlist_and_validation(self):
  page=self.browser.new_page();page.set_content('<p>Worker fixture</p>');page.evaluate('''()=>{window.chrome=window.chrome||{};chrome.runtime={id:'cvtest',onMessage:{addListener:f=>window.cvHandler=f}};chrome.windows={onFocusChanged:{addListener:()=>{}}};chrome.tabs={onActivated:{addListener:()=>{}},onUpdated:{addListener:()=>{}},get:async()=>({active:true,url:'https://chatgpt.com/c/test',windowId:3})};window.allowed=true;chrome.permissions={contains:async()=>allowed};window.calls=0;const c=document.createElement('canvas');c.width=20;c.height=20;window.png=c.toDataURL();window.realFetch=fetch;window.fetch=async(u,opts)=>{calls++;window.opts=opts;return realFetch(png);};}''');page.add_script_tag(content=(ROOT/'extensao/background.js').read_text(encoding='utf-8'));r=page.evaluate('''async()=>{const s={id:'cvtest',frameId:0,url:'https://chatgpt.com/c/test',tab:{id:4,windowId:3}},base={kind:'cv064_fetch',url:s.url,src:'https://images.openai.com/test.png'},run=(q,t=s)=>new Promise(ok=>cvHandler(q,t,ok));const a=await run({...base,src:'https://images.openai.com.evil.test/a.png'});const b=await run(base,{...s,frameId:1});allowed=false;const c=await run(base);allowed=true;const d=await run(base);return {a:a.reason,b:b.reason,c:c.reason,d:d.ok,calls,credentials:opts.credentials,redirect:opts.redirect};}''');page.close();self.assertEqual(r,{'a':'source_invalid','b':'sender_invalid','c':'permission_denied','d':True,'calls':1,'credentials':'omit','redirect':'error'})
