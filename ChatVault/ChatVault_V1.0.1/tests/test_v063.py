import unittest
import test_v06
class V063(unittest.TestCase):
 def test_visual_revisit_privacy_and_sequence(self):
  d=test_v06.observed();d['version']='0.6.3';d['diagnostic']['visualRevisit']={'targets':5,'attempts':3,'successes':2,'not_found':2,'skipped':0,'private':'https://secret.example/'};d['diagnostic']['visualReasons']={'image_cannot_fit':2,'image_not_hit':1,'https://secret.example/':1}
  r,_=test_v06.V06().go(d);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertEqual(r['visual_revisit'],{'targets':5,'attempts':3,'successes':2,'not_found':2,'skipped':0});self.assertEqual(r['visual_fallback']['rejection_reasons'],{'image_cannot_fit':2,'image_not_hit':1,'unknown':1})
