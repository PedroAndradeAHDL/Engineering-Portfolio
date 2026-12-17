import unittest
import test_v06
class ExternalAudit(unittest.TestCase):
 def test_external_methods_privacy(self):
  d=test_v06.observed();d['version']='0.6.4';d['messages'][0]['images'][0]['capture']['method']='isolated_crop';d['diagnostic']['externalRecovery']={'direct_attempts':3,'direct_successes':1,'isolated_attempts':2,'isolated_successes':1,'direct_reasons':{'http_error':1,'https://secret.example/':1},'private':'SECRET'}
  r,_=test_v06.V06().go(d);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertEqual(r['capture_methods']['isolated_crop'],1);self.assertEqual(r['visual_fallback']['image_references'],1);self.assertEqual(r['external_recovery']['direct_reasons'],{'http_error':1,'unknown':1});self.assertNotIn('SECRET',str(r));self.assertNotIn('secret.example',str(r))
 def test_direct_count(self):
  d=test_v06.observed();d['version']='0.6.4';d['messages'][0]['images'][0]['capture']['method']='extension_fetch';r,_=test_v06.V06().go(d);self.assertEqual(r['capture_methods']['extension_fetch'],1);self.assertEqual(r['visual_fallback']['image_references'],0)
