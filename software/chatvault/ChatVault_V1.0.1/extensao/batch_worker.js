'use strict';
const QKEY='cv07_queue';let serial=Promise.resolve();
const enqueue=fn=>{const p=serial.then(fn,fn);serial=p.catch(()=>{});return p;};
const loadQ=async()=>(await chrome.storage.local.get(QKEY))[QKEY]||null;
const saveQ=async q=>chrome.storage.local.set({[QKEY]:q});
const current=q=>q?.jobs[q.index];
const failJob=async(q,reason)=>{const j=current(q);if(j){j.status='failed';j.reason=reason;}q.running=false;await saveQ(q);};
async function beginNext(q){
 if(!q.running)return;const i=nextIndex(q);if(i<0){q.running=false;q.index=-1;await saveQ(q);return;}
 q.index=i;const j=q.jobs[i];j.attempt=crypto.randomUUID();j.status='opening';j.complete=false;delete j.reason;delete j.downloadId;delete j.file;await saveQ(q);
 try{const origin=new URL(j.url).origin;if(!await chrome.permissions.contains({origins:[origin+'/*']}))throw Error('permission_missing');
  let tab=null;if(q.tabId!=null)try{tab=await chrome.tabs.get(q.tabId);}catch(_){}
  if(tab){await chrome.tabs.update(tab.id,{active:true,url:j.url});await chrome.windows.update(tab.windowId,{focused:true});}
  else {tab=await chrome.tabs.create({url:j.url,active:true});q.tabId=tab.id;await saveQ(q);}
  // Covers instant completion, and onUpdated covers normal navigation.
  const now=await chrome.tabs.get(q.tabId);if(now.status==='complete'&&sameChat(now.url,j.url))await inject(q,now);
 }catch(_){await failJob(q,'navigation_or_permission');}
}
async function inject(q,t){const j=current(q);if(j?.status!=='opening'||t.id!==q.tabId)return;
 if(!sameChat(t.url,j.url)){await failJob(q,'unexpected_url');return;}
 try{
  j.status='capturing';await saveQ(q);
  await chrome.scripting.executeScript({target:{tabId:t.id},func:cfg=>{globalThis.__cv07Batch=cfg;},args:[{attempt:j.attempt,mode:q.mode,visual:q.visual,steps:q.steps,project:j.project,expectedUrl:j.url}]});
  await chrome.scripting.executeScript({target:{tabId:t.id},files:['capture.js']});
 }catch(_){await failJob(q,'injection_failed');}
}
async function reconcile(q){const j=current(q);if(j?.status!=='downloading')return;
 const items=await chrome.downloads.search({query:[filenameFor(j.attempt)]});const item=items.find(x=>matchDownload(x,j.attempt)&&typeof x.url==='string'&&x.url.startsWith('blob:'+new URL(j.url).origin+'/'));if(!item)return;
 const state=settledState(j,item);if(!state)return;j.status=state;j.downloadId=item.id;if(state==='captured'||state==='partial')j.file=item.filename;else j.reason='download_interrupted';
 if(state!=='captured')q.running=false;await saveQ(q);if(q.running)await beginNext(q);
}
chrome.tabs.onUpdated.addListener((id,change,t)=>{if(change.status==='complete'||change.url)enqueue(async()=>{const q=await loadQ();if(!q||q.tabId!==id)return;const j=current(q);if(j?.status==='capturing'&&(change.url||change.status==='complete')&&!sameChat(t.url,j.url)){await failJob(q,'navigation_changed');return;}if(change.status==='complete'){const now=await chrome.tabs.get(id);if(now.status==='complete')await inject(q,now);}}).catch(()=>{});});
chrome.tabs.onRemoved.addListener(id=>{enqueue(async()=>{const q=await loadQ();if(q?.tabId!==id)return;q.tabId=null;const j=current(q);if(j&&['opening','capturing'].includes(j.status)){j.status='failed';j.reason='tab_closed';q.running=false;}await saveQ(q);}).catch(()=>{});});
chrome.downloads.onChanged.addListener(()=>{enqueue(async()=>{const q=await loadQ();if(q)await reconcile(q);}).catch(()=>{});});
chrome.downloads.onCreated.addListener(()=>{enqueue(async()=>{const q=await loadQ();if(q)await reconcile(q);}).catch(()=>{});});
const managerURL=chrome.runtime.getURL('batch.html');
async function handle(req,sender){
 let q=await loadQ();const manager=sender.id===chrome.runtime.id&&sender.url===managerURL;
 if(req.kind==='cv07_result'){
  const j=current(q);if(sender.id!==chrome.runtime.id||sender.frameId!==0||sender.tab?.id!==q?.tabId||!j||j.status!=='capturing'||req.attempt!==j.attempt||!sameChat(sender.url,j.url)||!sameChat(req.url,j.url))return {ok:false};
  j.status='downloading';j.complete=req.complete===true;j.count=Number.isSafeInteger(req.count)&&req.count>=0?req.count:0;j.anchorMethod=req.anchorMethod==='experimental'?'experimental':'human';await saveQ(q);return {ok:true,filename:filenameFor(j.attempt)};
 }
 if(!manager)return {ok:false};
 if(req.kind==='cv07_status'){if(q)await reconcile(q);return {ok:true,q:await loadQ()};}
 if(req.kind==='cv07_create'){
  if(q&&(q.running||['opening','capturing','downloading'].includes(current(q)?.status)))throw Error('Pause e encerre a tarefa atual antes de criar outra fila.');
  const jobs=makeJobs(Array.isArray(req.items)?req.items.slice(0,500):[]);if(!jobs.length)throw Error('Nenhum link válido.');
  q={version:1,jobs,index:-1,tabId:null,running:false,mode:req.mode==='experimental'?'experimental':'supervised',visual:req.visual!==false,steps:Math.min(20000,Math.max(4,Number(req.steps)||1500))};await saveQ(q);return {ok:true};
 }
 if(!q)throw Error('Crie uma fila primeiro.');
 if(req.kind==='cv07_pause'){q.running=false;await saveQ(q);return {ok:true};}
 if(req.kind==='cv07_resume'){
  if(q.running)return {ok:true};const j=current(q);
  if(j?.status==='downloading'){await reconcile(q);q=await loadQ();if(current(q)?.status==='downloading')throw Error('Download pendente. Confira chrome://downloads; use Repetir se foi cancelado.');}
  if(['opening','capturing'].includes(current(q)?.status))throw Error('Tarefa em andamento/interrompida. Volte à aba de captura ou use Repetir.');
  if(['failed','partial'].includes(current(q)?.status))throw Error('Resolva a tarefa parcial/falha com Repetir ou Pular.');
  q.running=true;await saveQ(q);await beginNext(q);return {ok:true};
 }
 if(req.kind==='cv07_retry'||req.kind==='cv07_skip'){
  if(q.running)throw Error('Pause primeiro.');const j=current(q);if(!j||j.status==='captured')throw Error('Nenhuma tarefa a resolver.');
  // Close only our dedicated capture tab, never another tab. Old attempts cannot submit.
  const old=q.tabId;q.tabId=null;j.status=req.kind==='cv07_retry'?'pending':'skipped';q.index=-1;await saveQ(q);if(old!=null)try{await chrome.tabs.remove(old);}catch(_){}return {ok:true};
 }
 throw Error('Comando inválido.');
}
chrome.runtime.onMessage.addListener((req,sender,reply)=>{if(!req?.kind?.startsWith('cv07_'))return false;enqueue(()=>handle(req,sender)).then(reply,e=>reply({ok:false,error:String(e.message||e)}));return true;});
// Browser restart never silently resumes navigation. User can resume or retry.
chrome.runtime.onStartup.addListener(()=>{enqueue(async()=>{const q=await loadQ();if(!q)return;q.running=false;const j=current(q);if(j&&['opening','capturing'].includes(j.status)){j.status='failed';j.reason='browser_restarted';}q.tabId=null;await saveQ(q);await reconcile(q);}).catch(()=>{});});
