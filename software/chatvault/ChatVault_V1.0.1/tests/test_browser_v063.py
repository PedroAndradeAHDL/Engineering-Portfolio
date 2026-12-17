"""Visual recovery only; synthetic browser + mocked extension API."""
import unittest
import test_browser_v061
PNG='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2kAAAAASUVORK5CYII='
SETUP="()=>{window.chrome=window.chrome||{};window.chrome.runtime={sendMessage:async()=>({ok:true,data:'data:image/png;base64,"+PNG+"'})};}"
def img(style=''):
 return '<img style="display:block;width:100px;height:100px;'+style+'" src="data:image/png;base64,'+PNG+'">'
def pair(body):
 return '<main><div data-message-author-role="user" data-message-id="a">A</div><div data-message-author-role="assistant" data-message-id="b">'+body+'</div></main>'
class Visual(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  test_browser_v061.Adaptive.setUpClass();cls.runner=test_browser_v061.Adaptive()
 @classmethod
 def tearDownClass(cls):test_browser_v061.Adaptive.tearDownClass()
 def test_transparent_overlay_and_pointer_events(self):
  html=pair('<div style="position:relative;width:100px;height:100px">'+img('pointer-events:none;')+'<a style="position:absolute;inset:0;background:transparent"></a></div>')
  raw,r=self.runner.run_case(html,SETUP,visual=True,force_fail=True)
  self.assertEqual(r['capture_methods'],{'visible_crop':1});self.assertEqual(r['visual_fallback']['rejection_reasons'],{});self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
 def test_opaque_overlay_rejected(self):
  html=pair('<div style="position:relative;width:100px;height:100px">'+img()+'<div style="position:absolute;inset:0;background:#f00"></div></div>')
  raw,r=self.runner.run_case(html,SETUP,visual=True,force_fail=True)
  self.assertEqual(r['visual_fallback']['unique_successes'],0);self.assertGreater(r['visual_fallback']['rejection_reasons'].get('occluded',0),0);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
 def test_revisit_clipped_image_and_preserve_sequence(self):
  html=pair('<div style="height:160px;width:130px;overflow:auto"><div style="height:220px"></div>'+img()+'<div style="height:100px"></div></div>')
  raw,r=self.runner.run_case(html,SETUP,visual=True,force_fail=True)
  self.assertEqual([m['id'] for m in raw['messages']],['a','b']);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertEqual(r['visual_revisit']['successes'],1);self.assertEqual(r['capture_methods'],{'visible_crop':1})
 def test_revisit_cannot_fit(self):
  html=pair('<div style="height:70px;width:130px;overflow:hidden">'+img()+'</div>')
  raw,r=self.runner.run_case(html,SETUP,visual=True,force_fail=True)
  self.assertEqual(r['visual_fallback']['unique_successes'],0);self.assertEqual(r['visual_revisit']['successes'],0);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
