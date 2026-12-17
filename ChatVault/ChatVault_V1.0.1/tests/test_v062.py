import unittest
import test_v06
class V062(unittest.TestCase):
 def test_structural_metrics_privacy(self):
  d=test_v06.observed();d['version']='0.6.2';d['diagnostic']['structuralStats']={'snapshots':8,'offscreen_included':7,'offscreen_only_snapshots':2,'excluded_empty':1,'secret':'https://private.example/'};d['diagnostic']['visualReasons']={'window_unfocused':3,'https://secret.example':1};d['trace'][0]['structure']={'near_viewport':1,'offscreen_included':1,'secret':'https://private.example/'}
  r,_=test_v06.V06().go(d);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertEqual(r['structural_capture']['offscreen_included'],7);self.assertEqual(r['structural_capture']['offscreen_only_snapshots'],2);self.assertEqual(r['visual_fallback']['rejection_reasons'],{'window_unfocused':3,'unknown':1})
