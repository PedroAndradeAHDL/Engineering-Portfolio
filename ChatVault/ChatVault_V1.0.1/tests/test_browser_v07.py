"""Real Chromium DOM, simulated extension messaging; no account/network."""
import hashlib,json,os,tempfile,unittest
from pathlib import Path
from playwright.sync_api import sync_playwright
ROOT=Path(__file__).resolve().parents[1]
class BatchCapture(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.pw=sync_playwright().start();opts={'headless':True,'args':['--no-sandbox']};exe=os.getenv('CHATVAULT_CHROMIUM')
  if exe:opts['executable_path']=exe
  cls.browser=cls.pw.chromium.launch(**opts)
 @classmethod
 def tearDownClass(cls):cls.browser.close();cls.pw.stop()
 def run_mode(self,mode):
  page=self.browser.new_page(accept_downloads=True,viewport={'width':1000,'height':700})
  try:
   page.set_content('<main style="height:600px"><div class="group/user-message" data-accepted-prompt-id="u">Pergunta</div><div data-dil-message-id="a" data-dil-response="1">Resposta</div></main>')
   page.expose_function('cvTestSha',lambda b:hashlib.sha256(bytes(b)).hexdigest())
   page.evaluate('''mode=>{globalThis.__cv07Batch={mode,attempt:'00000000-0000-4000-8000-000000000000',visual:false,steps:60,project:'Teste'};window.chrome=window.chrome||{};window.results=[];chrome.runtime={sendMessage:async req=>{results.push(req);return {ok:true,filename:'CHATVAULT_LOTE_TESTE.json'};}};}''',mode)
   s=(ROOT/'extensao/capture.js').read_text(encoding='utf-8').replace("if(location.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(location.hostname)||!/(?:^|\\/)c\\/[^/]+/.test(location.pathname))return;",'').replace('function freshNavigation(){const n=','function freshNavigation(){return true;const n=')
   s=s.replace("const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),x=>x.toString(16).padStart(2,'0')).join('');","const sha=async bytes=>window.cvTestSha(Array.from(new Uint8Array(bytes.buffer||bytes,bytes.byteOffset||0,bytes.byteLength)));")
   with page.expect_download(timeout=35000) as download:
    page.add_script_tag(content=s);panel=page.locator('#chatvault-panel-v02');panel.locator('#anchorConfirm').wait_for(state='visible',timeout=20000)
    if mode=='supervised':
     page.wait_for_timeout(800);self.assertEqual(page.evaluate('results.length'),0);self.assertFalse(panel.locator('#anchorConfirm').is_disabled());panel.locator('#anchorConfirm').click()
   with tempfile.TemporaryDirectory() as t:
    p=Path(t)/'capture.json';download.value.save_as(p);raw=json.loads(p.read_text(encoding='utf-8'));self.assertEqual(raw['batch']['anchor_method'],'human' if mode=='supervised' else 'experimental');self.assertEqual([x['id'] for x in raw['messages']],['u','a']);self.assertTrue(raw['boundaries']['bottom']);self.assertEqual(download.value.suggested_filename,'CHATVAULT_LOTE_TESTE.json');self.assertTrue(page.evaluate('results[0].complete'))
  finally:page.close()
 def test_supervised(self):self.run_mode('supervised')
 def test_experimental(self):self.run_mode('experimental')
