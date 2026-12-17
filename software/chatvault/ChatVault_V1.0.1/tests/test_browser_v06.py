"""Synthetic browser tests: actual crop pixels, mocked extension transport; no account access."""
import json, os, tempfile, unittest, hashlib
from pathlib import Path
from playwright.sync_api import sync_playwright
from processar import process
ROOT=Path(__file__).resolve().parents[1]
PNG='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2kAAAAASUVORK5CYII='
class VisualOrder(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.pw=sync_playwright().start();opts={'headless':True,'args':['--no-sandbox']};exe=os.environ.get('CHATVAULT_CHROMIUM')
  if exe:opts['executable_path']=exe
  cls.browser=cls.pw.chromium.launch(**opts)
 @classmethod
 def tearDownClass(cls):cls.browser.close();cls.pw.stop()
 def run_capture(self,visual=False,gap=False):
  with tempfile.TemporaryDirectory() as t:
   page=self.browser.new_page(accept_downloads=True,viewport={'width':1000,'height':700});page.expose_function('cvTestSha',lambda b:hashlib.sha256(bytes(b)).hexdigest())
   if gap:
    page.set_content('<main style="height:650px;overflow:auto;position:relative"><div id="items" style="height:2000px;position:relative"></div></main>')
    page.evaluate('''()=>{const s=document.querySelector('main');const update=()=>{const i=Math.min(3,Math.floor(s.scrollTop/400));const c=document.querySelector('#items');c.innerHTML='';const e=document.createElement('div');e.dataset.messageAuthorRole='user';e.dataset.messageId='g'+i;e.style.cssText=`position:absolute;top:${i*400}px;height:120px`;e.textContent='mensagem '+i;c.append(e);};s.addEventListener('scroll',update);update();}''')
   else:
    page.set_content('<main><div data-message-author-role="user" data-message-id="a">Pergunta</div><div data-message-author-role="assistant" data-message-id="b"><img style="width:64px;height:64px" src="data:image/png;base64,'+PNG+'"></div></main>')
    page.evaluate("""png=>{window.chrome=window.chrome||{};window.chrome.runtime={sendMessage:async r=>({ok:true,data:'data:image/png;base64,'+png})};}""",PNG)
   source=(ROOT/'extensao/capture.js').read_text(encoding='utf-8')
   source=source.replace("if(location.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(location.hostname)||!/(?:^|\\/)c\\/[^/]+/.test(location.pathname))return;",'')
   source=source.replace("function freshNavigation(){const n=", "function freshNavigation(){return true;const n=")
   source=source.replace("const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),x=>x.toString(16).padStart(2,'0')).join('');","const sha=async bytes=>window.cvTestSha(Array.from(new Uint8Array(bytes.buffer||bytes,bytes.byteOffset||0,bytes.byteLength)));")
   if not gap:source=source.replace('async function fetchImage(src,limit){','async function fetchImage(src,limit){throw Error("synthetic CORS");').replace('function imageCanvas(x){','function imageCanvas(x){throw Error("synthetic taint");')
   page.add_script_tag(content=source);panel=page.locator('#chatvault-panel-v02');page.bring_to_front()
   if visual:panel.locator('#visual').check()
   panel.locator('#start').click();panel.locator('#anchorConfirm').wait_for(state='visible',timeout=20000);panel.locator('#anchorConfirm').click()
   page.wait_for_function("!document.querySelector('#chatvault-panel-v02').shadowRoot.querySelector('#save').disabled",timeout=120000)
   with page.expect_download() as d:panel.locator('#save').click()
   f=Path(t)/'capture.json';d.value.save_as(f);r,_,_=process(f,Path(t)/'results');page.close();return r
 def test_order_gap_stops(self):
  r=self.run_capture(gap=True);self.assertEqual(r['errors'],['order_gap']);self.assertFalse(r['boundary_reached']['bottom']);self.assertEqual(r['messages'],1);self.assertEqual(r['sequence_status'],'UNVERIFIED')
 def test_visible_crop_mock(self):
  r=self.run_capture(visual=True);self.assertEqual(r['image_capture'],{'ok':1});self.assertEqual(r['capture_methods'],{'visible_crop':1});self.assertEqual(r['visual_fallback']['image_references'],1)
 def test_visual_not_enabled(self):
  r=self.run_capture();self.assertEqual(r['image_capture'],{'unavailable_or_cors':1});self.assertEqual(r['visual_fallback']['attempts'],0)
 def test_worker_crop_coordinates_and_security(self):
  page=self.browser.new_page();page.set_content('<p>synthetic worker</p>')
  page.evaluate("""()=>{const c=document.createElement('canvas');c.width=200;c.height=160;const g=c.getContext('2d');g.fillStyle='#ff0000';g.fillRect(0,0,200,160);g.fillStyle='#0000ff';g.fillRect(40,60,80,60);window.testScreen=c.toDataURL('image/png');window.testActive=true;window.testFocused=true;window.testSwitch=false;window.calls=0;window.testUrl='https://chatgpt.com/c/localtest';window.chrome=window.chrome||{};chrome.runtime={id:'cvtest',onMessage:{addListener:f=>window.cvHandler=f}};chrome.windows={onFocusChanged:{addListener:f=>window.cvWindowFocus=f},get:async()=>({focused:testFocused,state:'normal'})};chrome.tabs={onActivated:{addListener:f=>window.cvActivated=f},onUpdated:{addListener:f=>window.cvUpdated=f},get:async()=>({active:testActive,url:testUrl,windowId:3}),captureVisibleTab:async()=>{calls++;if(testSwitch)cvActivated();return testScreen;}};}""")
  page.add_script_tag(content=(ROOT/'extensao/background.js').read_text(encoding='utf-8'))
  result=page.evaluate("""async()=>{const s={id:'cvtest',frameId:0,url:testUrl,tab:{id:4,windowId:3}},r={kind:'cv06_crop',url:testUrl,rect:{x:20,y:30,width:40,height:30,viewportWidth:100,viewportHeight:80}},invoke=(q,t=s)=>new Promise(ok=>cvHandler(q,t,ok));const invalid=await invoke({...r,url:'https://evil.example/' });const out=await invoke(r);const b=await createImageBitmap(await(await fetch(out.data)).blob());const c=new OffscreenCanvas(b.width,b.height);const g=c.getContext('2d');g.drawImage(b,0,0);const pixel=Array.from(g.getImageData(5,5,1,1).data);testActive=false;const inactive=await invoke(r);testActive=true;testFocused=false;const unfocused=await invoke(r);testFocused=true;testSwitch=true;const switched=await invoke(r);return {invalid:invalid.ok,ok:out.ok,w:b.width,h:b.height,pixel,inactive:inactive.ok,unfocused:unfocused.reason,switched:switched.ok,calls};}""")
  page.close();self.assertEqual(result,{'invalid':False,'ok':True,'w':80,'h':60,'pixel':[0,0,255,255],'inactive':False,'unfocused':'window_unfocused','switched':False,'calls':2})
