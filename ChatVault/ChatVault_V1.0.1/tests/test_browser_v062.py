"""Structural overlap and focus regression (synthetic Chromium)."""
import unittest
import test_browser_v061

class Structural(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  test_browser_v061.Adaptive.setUpClass();cls.runner=test_browser_v061.Adaptive()
 @classmethod
 def tearDownClass(cls):test_browser_v061.Adaptive.tearDownClass()
 def test_offscreen_bridge(self):
  html='<main style="height:650px;overflow:auto;position:relative"><div id="items" style="height:8500px;position:relative"></div></main>'
  setup='''()=>{const s=document.querySelector('main'),c=document.querySelector('#items');function update(){const y=s.scrollTop,ids=y<1600?[0,1]:y<5700?[1,2]:[2,3];c.innerHTML='';for(const i of ids){const e=document.createElement('div');e.dataset.messageAuthorRole=i%2?'assistant':'user';e.dataset.messageId='m'+i;e.style.cssText=`position:absolute;top:${[0,500,6600,7900][i]}px;height:100px`;e.textContent='Mensagem '+i;c.append(e);}}s.addEventListener('scroll',update);update();}'''
  raw,r=self.runner.run_case(html,setup);self.assertEqual([m['id'] for m in raw['messages']],['m0','m1','m2','m3']);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertGreater(r['structural_capture']['offscreen_only_snapshots'],0);self.assertTrue(r['boundary_reached']['bottom'])
 def test_hidden_and_empty_excluded(self):
  html='<main><div data-message-author-role="user" data-message-id="a">A</div><div hidden data-message-author-role="assistant" data-message-id="stale">Outro chat</div><div data-message-author-role="assistant" data-message-id="shell"></div><div data-message-author-role="assistant" data-message-id="b">B</div></main>'
  raw,r=self.runner.run_case(html);self.assertEqual([m['id'] for m in raw['messages']],['a','b']);self.assertGreater(r['structural_capture']['excluded_empty'],0)
 def test_document_unfocused_crop(self):
  png='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2kAAAAASUVORK5CYII='
  html='<main><div data-message-author-role="user" data-message-id="a">Pergunta</div><div data-message-author-role="assistant" data-message-id="b"><img style="width:64px;height:64px" src="data:image/png;base64,'+png+'"></div></main>'
  setup="()=>{document.hasFocus=()=>false;window.chrome=window.chrome||{};window.chrome.runtime={sendMessage:async()=>({ok:true,data:'data:image/png;base64,"+png+"'})};}"
  raw,r=self.runner.run_case(html,setup,visual=True,force_fail=True);self.assertEqual(r['capture_methods'],{'visible_crop':1});self.assertEqual(r['visual_fallback']['rejection_reasons'],{})
