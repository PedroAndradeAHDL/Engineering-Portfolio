'use strict';
// activeTab for crops; optional, narrowly scoped permission for external image download.
let busy=false,lastShot=0,activationEpoch=0;
chrome.windows.onFocusChanged.addListener(()=>{activationEpoch++;});
chrome.tabs.onActivated.addListener(()=>{activationEpoch++;});
chrome.tabs.onUpdated.addListener((_id,change)=>{if(change.url||change.status==='loading')activationEpoch++;});
// Match the same strict conversation identity as capture.js and batch_core.js.
function workerChatRoute(value){try{const u=new URL(value);if(u.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(u.hostname)||u.username||u.password||u.port)return null;const m=/^\/(?:g\/[^/]+\/)?c\/([A-Za-z0-9_-]+)\/?$/.exec(u.pathname);return m?{origin:u.origin,id:m[1]}:null;}catch(_){return null;}}
function workerSameChat(a,b){const x=workerChatRoute(a),y=workerChatRoute(b);return !!(x&&y&&x.origin===y.origin&&x.id===y.id);}
function validImageSender(req,sender){return !!(sender?.id===chrome.runtime.id&&sender.frameId===0&&Number.isInteger(sender.tab?.id)&&Number.isInteger(sender.tab?.windowId)&&(!sender.documentLifecycle||sender.documentLifecycle==='active')&&workerSameChat(req?.url,sender.url));}
function sameActiveImageTab(t,sender,req){return !!(t?.active&&t.windowId===sender.tab.windowId&&(t.id==null||t.id===sender.tab.id)&&workerSameChat(t.url,req.url));}
async function cropVisible(req,sender){
 if(busy)return {ok:false,reason:'worker_busy'};
 if(!validImageSender(req,sender))return {ok:false,reason:'sender_invalid'};
 const r=req.rect;if(!r||!['x','y','width','height','viewportWidth','viewportHeight'].every(k=>typeof r[k]==='number'&&Number.isFinite(r[k]))||r.x<0||r.y<0||r.width<8||r.height<8||r.viewportWidth<=0||r.viewportHeight<=0||r.x+r.width>r.viewportWidth+.01||r.y+r.height>r.viewportHeight+.01)return {ok:false,reason:'rect_invalid'};
 busy=true;const epoch=activationEpoch;
 async function check(){const t=await chrome.tabs.get(sender.tab.id);if(epoch!==activationEpoch||!sameActiveImageTab(t,sender,req))throw Error('tab_changed');const w=await chrome.windows.get(t.windowId);if(!w.focused||w.state==='minimized')throw Error('window_unfocused');if(epoch!==activationEpoch)throw Error('tab_changed');return true;}
 try{
  if(!await check())return {ok:false,reason:'tab_changed'};const wait=600-(Date.now()-lastShot);if(wait>0)await new Promise(resolve=>setTimeout(resolve,wait));if(!await check())return {ok:false,reason:'tab_changed'};
  lastShot=Date.now();const screen=await chrome.tabs.captureVisibleTab(sender.tab.windowId,{format:'png'});if(!await check())return {ok:false,reason:'tab_changed'};
  const image=await createImageBitmap(await (await fetch(screen)).blob());try{
   const sx=image.width/r.viewportWidth,sy=image.height/r.viewportHeight;if(!Number.isFinite(sx)||!Number.isFinite(sy)||Math.abs(sx/sy-1)>.03)return {ok:false,reason:'scale_mismatch'};
   const x=Math.ceil(r.x*sx),y=Math.ceil(r.y*sy),w=Math.floor((r.x+r.width)*sx)-x,h=Math.floor((r.y+r.height)*sy)-y;if(w<1||h<1||w*h>32e6||x+w>image.width||y+h>image.height)return {ok:false,reason:'crop_bounds'};
   const c=new OffscreenCanvas(w,h);c.getContext('2d').drawImage(image,x,y,w,h,0,0,w,h);const blob=await c.convertToBlob({type:'image/png'});if(blob.size>24*1024**2)return {ok:false,reason:'too_large'};if(!await check())return {ok:false,reason:'tab_changed'};
   const bytes=new Uint8Array(await blob.arrayBuffer());let str='';for(let i=0;i<bytes.length;i+=8192)str+=String.fromCharCode(...bytes.subarray(i,i+8192));return {ok:true,data:'data:image/png;base64,'+btoa(str)};
  }finally{image.close();}
 }catch(e){const m=String(e?.message||'');return {ok:false,reason:['tab_changed','window_unfocused'].includes(m)?m:/permission|activeTab|not allowed|access/i.test(m)?'permission_denied':/quota|MAX_CAPTURE/i.test(m)?'capture_rate_limit':'worker_api_error'};}finally{busy=false;}
}


const imageOrigin='https://images.openai.com';
async function fetchExternal(req,sender){
 const fail=reason=>({ok:false,reason});
 if(!validImageSender(req,sender))return fail('sender_invalid');
 let u;try{u=new URL(req.src);}catch(_){return fail('source_invalid');}
 if(u.origin!==imageOrigin||u.username||u.password||u.hash)return fail('source_invalid');
 const sameTab=async()=>{const t=await chrome.tabs.get(sender.tab.id);return sameActiveImageTab(t,sender,req);};
 let timer;try{
  if(!await sameTab())return fail('tab_changed');
  if(!await chrome.permissions.contains({origins:[imageOrigin+'/*']}))return fail('permission_denied');
  const ctl=new AbortController();timer=setTimeout(()=>ctl.abort(),8000);
  const r=await fetch(u.href,{credentials:'omit',redirect:'error',referrerPolicy:'no-referrer',signal:ctl.signal});
  if(!r.ok)return fail('http_error');
  const mime=(r.headers.get('content-type')||'').split(';')[0].trim().toLowerCase();
  if(!['image/png','image/jpeg','image/webp','image/gif','image/avif','image/bmp'].includes(mime))return fail('not_image');
  const cap=24*1024**2;if(Number(r.headers.get('content-length'))>cap)return fail('too_large');
  if(!r.body)return fail('fetch_error');const reader=r.body.getReader(),chunks=[];let size=0;
  while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>cap){await reader.cancel();return fail('too_large');}chunks.push(value);}
  const blob=new Blob(chunks,{type:mime});let image;try{image=await createImageBitmap(blob);if(!image.width||!image.height||image.width*image.height>32e6)return fail('too_large');}catch(_){return fail('decode_failed');}finally{image?.close();}
  if(!await sameTab())return fail('tab_changed');
  const bytes=new Uint8Array(await blob.arrayBuffer());let str='';for(let i=0;i<bytes.length;i+=8192)str+=String.fromCharCode(...bytes.subarray(i,i+8192));if(!await sameTab())return fail('tab_changed');return {ok:true,data:'data:'+mime+';base64,'+btoa(str)};
 }catch(_){return fail('fetch_error');}finally{clearTimeout(timer);}
}
chrome.runtime.onMessage.addListener((req,sender,reply)=>{const handler=req?.kind==='cv064_fetch'?fetchExternal:req?.kind==='cv06_crop'?cropVisible:null;if(!handler)return false;handler(req,sender).then(reply,()=>reply({ok:false,reason:'worker_api_error'}));return true;});

// Batch orchestration is isolated from the frozen image worker.
if(typeof importScripts==='function')importScripts('batch_core.js','batch_worker.js');
