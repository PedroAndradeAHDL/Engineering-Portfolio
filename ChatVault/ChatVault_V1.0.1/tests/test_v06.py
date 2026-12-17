import base64, hashlib, json, tempfile, unittest, zipfile
from pathlib import Path
from processar import process
from renderizar import build_html
from test_processor import fixture

def observed():
    d=fixture();d['version']='0.6.0';d['diagnostic']={'scopeLocked':True,'scopeViolation':False,'freshNavigation':True,'anchorConfirmed':True,'firstKey':'id:a','lastKey':'id:b','visualEnabled':True,'visualAttempts':1,'visualSuccess':1};d['messages'][0]['images'][0]['capture']['method']='visible_crop'
    d['trace']=[{'direction':1,'state':{'top':0,'height':200,'viewport':200},'dom_count':2,'captured':2,'total':2,'selector':'native','keys':['id:a','id:b']}]
    return d
class V06(unittest.TestCase):
    def go(self,d):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t);f=p/'capture.json';f.write_text(json.dumps(d),encoding='utf-8');r,z,out=process(f,p/'results')
            with zipfile.ZipFile(z) as f:
                raw=b''.join(f.read(n) for n in f.namelist());self.assertNotIn(b'id:a',raw);self.assertNotIn(b'id:b',raw);self.assertNotIn(b'SEGREDO_TESTE',raw);self.assertNotIn(b'https://',raw)
            return r,json.loads((out/'conversa_local.json').read_text(encoding='utf-8'))
    def test_verified_chain_and_crop(self):
        r,_=self.go(observed());self.assertEqual(r['scope_status'],'ANCHORED');self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED');self.assertEqual(r['visual_fallback']['image_references'],1);self.assertFalse(r['completeness_proven'])
    def test_gap(self):
        d=observed();d['trace']=[{**d['trace'][0],'captured':1,'keys':['id:a']},{**d['trace'][0],'captured':1,'keys':['id:b']}];d['edges']=[];r,_=self.go(d);self.assertEqual(r['sequence_status'],'UNVERIFIED');self.assertEqual(r['sequence_evidence']['overlap_gaps'],1);self.assertTrue(r['ordering_ambiguous'])
    def test_inconsistent_edges(self):
        d=observed();d['edges'].append(['id:b','id:a']);r,_=self.go(d);self.assertFalse(r['sequence_evidence']['edges_match']);self.assertTrue(r['ordering_cycle']);self.assertEqual(r['sequence_status'],'UNVERIFIED')
    def test_missing_anchor_or_snapshot(self):
        d=observed();d['diagnostic']['anchorConfirmed']=False;r,_=self.go(d);self.assertEqual(r['scope_status'],'UNVERIFIED');self.assertEqual(r['sequence_status'],'UNVERIFIED')
        d=observed();d['trace'][0]['keys']=['id:a'];d['trace'][0]['captured']=1;r,_=self.go(d);self.assertEqual(r['sequence_evidence']['missing_observations'],1);self.assertEqual(r['sequence_status'],'UNVERIFIED')
    def test_partial_warning_html(self):
        d=observed();d['stopped']=True;d['boundaries']['bottom']=False;r,l=self.go(d)
        with tempfile.TemporaryDirectory() as t:
            h,_=build_html(l,Path(t));self.assertIn('Sequência não verificada',h);self.assertIn('Limites da conversa não atingidos',h);self.assertIn('recortes da apresentação visível',h)
