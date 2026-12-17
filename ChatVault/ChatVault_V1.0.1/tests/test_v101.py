import unittest
import test_v06
class RoleAudit(unittest.TestCase):
 def test_legacy_user_only_warns(self):
  d=test_v06.observed();d['version']='0.6.4';d['messages']=d['messages'][:1];d['edges']=[];d['trace'][0].update(keys=['id:a'],captured=1,total=1);d['diagnostic']['lastKey']='id:a'
  r,_=test_v06.V06().go(d);self.assertTrue(r['missing_interlocutor']);self.assertEqual(r['sequence_status'],'UNVERIFIED');self.assertEqual(r['status'],'DIAGNOSTIC_WITH_WARNINGS')
 def test_new_version_supported(self):
  d=test_v06.observed();d['version']='0.6.5';r,_=test_v06.V06().go(d);self.assertFalse(r['missing_interlocutor']);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
