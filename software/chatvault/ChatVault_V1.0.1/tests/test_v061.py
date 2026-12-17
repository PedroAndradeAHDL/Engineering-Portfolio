import unittest
import test_v06
from test_v06 import observed

class V061(unittest.TestCase):
    def test_adaptive_metrics_and_privacy(self):
        d=observed();d['version']='0.6.1'
        d['diagnostic'].update(seekPasses=2,seekSamples=18,gapRecoveries=1,gapAttempts=2,emptyRetries=3,visualReasons={'occluded':2,'permission_denied':1,'https://secret.example/id':4})
        r,_=test_v06.V06().go(d)
        self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
        self.assertEqual(r['adaptive_capture'],dict(seekPasses=2,seekSamples=18,gapRecoveries=1,gapAttempts=2,emptyRetries=3))
        self.assertEqual(r['visual_fallback']['rejection_reasons'],{'occluded':2,'permission_denied':1,'unknown':4})
    def test_unresolved_gap_not_certified(self):
        d=observed();d['version']='0.6.1';d['errors']=['order_gap'];d['boundaries']['bottom']=False;d['diagnostic']['orderGaps']=1
        d['diagnostic']['failure']={'stage':'recover_gap','name':'Error'}
        r,_=test_v06.V06().go(d)
        self.assertEqual(r['sequence_status'],'UNVERIFIED');self.assertEqual(r['failure_stage'],'recover_gap')
