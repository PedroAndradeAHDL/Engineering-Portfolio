"""Local synthetic DOM, no real accounts or external network."""
import unittest
from processar import order
import test_browser_v061

HTML='<main style="height:650px;overflow:auto;position:relative"><div id="items" style="height:4000px;position:relative"></div></main>'
USER='<div class="group/user-message" data-accepted-prompt-id="u">Pergunta</div>'
LEGACY='<div data-chatgpt-selection-conversation-id="abc" data-chatgpt-selection-message-id="a"><div data-markdown-text-style="assistant-message"><p>Resposta antiga</p><table><tr><td>42</td></tr></table><span class="katex"><math><semantics><mi>x</mi><annotation encoding="application/x-tex">x</annotation></semantics></math></span></div></div>'
class Compatibility(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  test_browser_v061.Adaptive.setUpClass();cls.runner=test_browser_v061.Adaptive()
 @classmethod
 def tearDownClass(cls):test_browser_v061.Adaptive.tearDownClass()
 def test_mixed_layout(self):
  raw,r=self.runner.run_case('<main>'+USER+LEGACY+'<div data-message-author-role="user" data-message-id="u2">Outra pergunta</div><div data-dil-message-id="a2" data-dil-response="1">Nova resposta</div></main>')
  self.assertEqual([m['id'] for m in raw['messages']],['u','a','u2','a2']);self.assertEqual(r['math']['latex'],1);self.assertEqual(r['element_counts']['tables'],1);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
 def test_persistent_tail(self):
  setup='''()=>{const s=document.querySelector('main'),c=document.querySelector('#items');function update(){const start=Math.max(0,Math.floor(s.scrollTop/320)-1),end=Math.min(12,start+5);c.innerHTML='';const ids=[...new Set([...Array.from({length:end-start},(_,i)=>start+i),11])].sort((a,b)=>a-b);for(const i of ids){const e=document.createElement('div');e.style.cssText=`position:absolute;top:${i*320}px;height:300px`;if(i%2){e.dataset.chatgptSelectionConversationId='abc';e.dataset.chatgptSelectionMessageId='m'+i;e.innerHTML='<div data-markdown-text-style="assistant-message">Mensagem '+i+'</div>';}else{e.className='group/user-message';e.dataset.acceptedPromptId='m'+i;e.textContent='Mensagem '+i;}c.append(e);}}s.addEventListener('scroll',update);update();}'''
  raw,r=self.runner.run_case(HTML,setup);self.assertEqual([m['id'] for m in order(raw['messages'],raw['edges'])[0]],['m'+str(i) for i in range(12)]);self.assertNotIn('id:m11',raw['trace'][0]['keys']);self.assertGreater(r['structural_capture']['deferred_remote'],0);self.assertEqual(r['sequence_status'],'OBSERVED_CHAIN_VERIFIED')
 def test_native_id_survives_mutation(self):
  setup='''()=>{let n=0;setInterval(()=>{const e=document.querySelector('[data-chatgpt-selection-message-id]');e.setAttribute('data-changing',String(++n));},180);}'''
  raw,r=self.runner.run_case('<main>'+USER+LEGACY+'</main>',setup);self.assertEqual([m['id'] for m in raw['messages']],['u','a']);self.assertEqual(r['identities'],{'id':2})
 def test_persistent_tail_cannot_mask_gap(self):
  setup='''()=>{const s=document.querySelector('main'),c=document.querySelector('#items');function update(){c.innerHTML='';const ids=s.scrollTop<300?[0,1,11]:[4,5,11];for(const i of ids){let e=document.createElement('div');e.dataset.messageAuthorRole=i%2?'assistant':'user';e.dataset.messageId='m'+i;e.style.cssText=`position:absolute;top:${i*320}px;height:300px`;e.textContent='Mensagem '+i;c.append(e);}}s.addEventListener('scroll',update);update();}'''
  raw,r=self.runner.run_case(HTML,setup);self.assertIn('order_gap',raw['errors']);self.assertNotIn('id:m11',raw['trace'][0]['keys']);self.assertFalse(raw['boundaries']['bottom']);self.assertEqual(r['sequence_status'],'UNVERIFIED')
 def test_missing_role(self):
  raw,r=self.runner.run_case('<main>'+USER+'</main>');self.assertIn('missing_interlocutor',raw['errors']);self.assertTrue(r['missing_interlocutor']);self.assertEqual(r['sequence_status'],'UNVERIFIED')
