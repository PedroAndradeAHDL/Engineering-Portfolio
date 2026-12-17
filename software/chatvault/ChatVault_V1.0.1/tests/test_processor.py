import base64, hashlib, json, tempfile, unittest, zipfile
from pathlib import Path
from processar import process, order

def fixture():
    raw=b'asset';h=hashlib.sha256(raw).hexdigest()
    def msg(k,role):return {'key':k,'role':role,'text':'SEGREDO_TESTE','html':'<p>SEGREDO_TESTE</p>','formulas':[],'images':[],'counts':{},'turn':None}
    a,b=msg('id:a','user'),msg('id:b','assistant');b['images']=[{'src':'https://secret.test/','capture':{'status':'ok','sha256':h,'method':'original_fetch'}}];b['formulas']=[{'latex':'x^2','mathml':'<math/>'}]
    return {'schema':'chatvault.capture','version':'0.2.0','source':{'url':'https://chatgpt.com/c/secret','title':'SEGREDO_TESTE'},'messages':[b,a],'edges':[['id:a','id:b']],'assets':[{'sha256':h,'mime':'image/png','bytes':len(raw),'data':base64.b64encode(raw).decode()}],'trace':[],'boundaries':{'top':True,'bottom':True},'stopped':False,'errors':[],'collisions':0,'changes':0}
class Processor(unittest.TestCase):
    def run_fixture(self,d):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t);f=p/'capture.json';f.write_text(json.dumps(d),encoding='utf-8');r,z,target=process(f,p/'results')
            with zipfile.ZipFile(z) as a:
                self.assertEqual(set(a.namelist()),{'diagnostico_compartilhavel.json','scroll_compartilhavel.json'});shared=b''.join(a.read(n) for n in a.namelist())
                self.assertNotIn(b'SEGREDO_TESTE',shared);self.assertNotIn(b'https://',shared)
            local=json.loads((target/'conversa_local.json').read_text(encoding='utf-8'));return r,local
    def test_order_and_privacy(self):
        r,l=self.run_fixture(fixture());self.assertEqual([m['key'] for m in l['messages']],['id:a','id:b']);self.assertEqual(r['image_capture'],{'ok':1});self.assertFalse(r['completeness_proven']);self.assertEqual(r['math']['latex'],1)
    def test_invalid_hash(self):
        d=fixture();d['assets'][0]['data']='AAAA';r,l=self.run_fixture(d);self.assertEqual(r['invalid_assets'],1);self.assertEqual(r['missing_asset_references'],1)
    def test_partial(self):
        d=fixture();d['stopped']=True;d['boundaries']['bottom']=False;r,_=self.run_fixture(d);self.assertEqual(r['status'],'DIAGNOSTIC_WITH_WARNINGS')
    def test_cycle_and_ambiguity(self):
        d=fixture();_,cycle,_=order(d['messages'],d['edges']+[['id:b','id:a']]);self.assertTrue(cycle);_,_,amb=order(d['messages'],[]);self.assertTrue(amb)
    def test_path_traversal(self):
        d=fixture();d['assets'][0]['sha256']='../../bad';r,_=self.run_fixture(d);self.assertEqual(r['invalid_assets'],1)
if __name__=='__main__':unittest.main()
