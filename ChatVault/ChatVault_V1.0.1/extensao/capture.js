(()=>{
'use strict';
const VERSION='0.6.5', HOST='chatvault-panel-v02';
if(document.getElementById(HOST))return;
const batch=globalThis.__cv07Batch||null;delete globalThis.__cv07Batch;
let batchAnchorMethod='human';
if(location.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(location.hostname)||!/(?:^|\/)c\/[^/]+/.test(location.pathname))return;
// Fail closed: never enumerate messages from the entire document.
let lockedRoot=null,lockedUrl=null,lockedScroll=null,lastObservedUrl=null;
let navigationStats={accepted_url_changes:0,rejected_url_changes:0};
function conversationRoute(value){try{const u=new URL(value);if(u.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(u.hostname)||u.username||u.password||u.port)return null;const m=/^\/(?:g\/[^/]+\/)?c\/([A-Za-z0-9_-]+)\/?$/.exec(u.pathname);return m?{origin:u.origin,id:m[1]}:null;}catch(_){return null;}}
function sameConversation(a,b){const x=conversationRoute(a),y=conversationRoute(b);return !!(x&&y&&x.origin===y.origin&&x.id===y.id);}

function freshNavigation(){const n=performance.getEntriesByType('navigation')[0];try{const u=new URL(n.name);return sameConversation(u.href,location.href);}catch(_){return false;}}
function visible(e){
 if(!e?.isConnected)return false;
 for(let x=e;x;x=x.parentElement){const st=getComputedStyle(x);if(x.hidden||x.inert||x.getAttribute('aria-hidden')==='true'||st.display==='none'||st.visibility==='hidden'||st.visibility==='collapse'||Number(st.opacity)===0)return false;}
 const r=e.getBoundingClientRect();return r.width>1&&r.height>1&&r.right>0&&r.left<innerWidth&&r.bottom>0&&r.top<innerHeight;
}
function mainCandidates(){return [...document.querySelectorAll('main,[role="main"]')].filter(visible).filter(e=>!e.parentElement?.closest('main,[role="main"]'));}
const root=()=>lockedRoot||mainCandidates()[0]||null;
function validateScope(){const mains=mainCandidates();if(lockedUrl!==null){const now=location.href;if(now!==lockedUrl&&!sameConversation(lockedUrl,now)){navigationStats.rejected_url_changes++;throw Error('page_changed');}if(now!==lastObservedUrl){navigationStats.accepted_url_changes++;lastObservedUrl=now;}}if(mains.length!==1)throw Error(mains.length?'ambiguous_scope':'no_visible_scope');if(lockedRoot&&mains[0]!==lockedRoot)throw Error('scope_changed');return mains[0];}
function inside(e,r){for(let x=e;x;x=composedParent(x))if(x===r)return true;return false;}
function eligible(e,r){for(let x=e;x&&x!==r;x=composedParent(x)){const st=getComputedStyle(x);if(x.hidden||x.inert||x.getAttribute('aria-hidden')==='true'||st.display==='none'||st.visibility==='hidden'||st.visibility==='collapse'||Number(st.opacity)===0)return false;}return inside(e,r);}

const roleSel='[data-message-author-role]', turnSel='[data-testid^="conversation-turn-"], [data-turn-id], [data-turn="user"], [data-turn="assistant"]', mathSel='.katex, mjx-container, math, [data-latex], [data-tex]';
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const topLevel=(r,s)=>[...r.querySelectorAll(s)].filter(e=>!e.parentElement?.closest(s));
const probes={native_user:'[data-accepted-prompt-id][class~="group/user-message"]',native_assistant:'[data-dil-message-id][data-dil-response]',selection_assistant:'[data-chatgpt-selection-message-id][data-chatgpt-selection-conversation-id]',main:'main',role:roleSel,turn:turnSel,message_id:'[data-message-id]',article:'main article',markdown:'main .markdown',prose:'main .prose',main_role:'[role="main"]',scroll_anchor:'[data-scroll-anchor]',sections:'main section',paragraphs:'main p',divs:'main div',buttons:'main button',composer:'textarea, [contenteditable="true"]',iframes:'iframe',custom_elements:'main *'};
let manual={user:'',assistant:''};
const userSel=probes.native_user, dilSel=probes.native_assistant, selectionSel=probes.selection_assistant, nativeSel=userSel+','+dilSel+','+selectionSel;
function nativeRole(e){if(e.matches(userSel))return 'user';if(e.matches(dilSel))return 'assistant';if(e.matches(selectionSel)&&!e.closest(userSel)&&e.querySelector('[data-markdown-text-style="assistant-message"]'))return 'assistant';return null;}
function nativeId(e){return e.getAttribute('data-dil-message-id')||e.getAttribute('data-accepted-prompt-id')||(nativeRole(e)==='assistant'?e.getAttribute('data-chatgpt-selection-message-id'):null);}
function validateMessageScope(e){const expected=conversationRoute(lockedUrl||location.href)?.id;for(const attr of ['data-chatgpt-selection-conversation-id','data-response-annotation-conversation']){const declared=e.getAttribute(attr);if(expected&&declared&&declared!==expected)throw Error('message_scope_changed');}}
function roots(doc=root()){if(!doc)return [];const out=[doc];for(let i=0;i<out.length;i++)for(const e of out[i].querySelectorAll('*'))if(e.shadowRoot&&e.id!==HOST)out.push(e.shadowRoot);return out;}
function probe(){const rs=roots(),counts=Object.fromEntries(Object.entries(probes).map(([k,v])=>[k,document.querySelectorAll(v).length]));delete counts.custom_elements; const m=root()||document.createElement("main");counts.visible_main=mainCandidates().length;counts.main_text_chars=(m.innerText||'').length;counts.main_children=m.children.length;counts.main_visible_boxes=[...m.querySelectorAll('div,section,article,p')].filter(e=>e.getBoundingClientRect().height>10&&e.getBoundingClientRect().width>10).length;counts.main_data_attrs=[...m.querySelectorAll('*')].filter(e=>[...e.attributes].some(a=>a.name.startsWith('data-'))).length;counts.main_math=m.querySelectorAll(mathSel).length;counts.main_images=m.querySelectorAll('img').length;counts.open_shadow_roots=rs.length-1;counts.shadow_role=rs.slice(1).reduce((n,r)=>n+r.querySelectorAll(roleSel).length,0);counts.shadow_turn=rs.slice(1).reduce((n,r)=>n+r.querySelectorAll(turnSel).length,0);counts.shadow_message_id=rs.slice(1).reduce((n,r)=>n+r.querySelectorAll('[data-message-id]').length,0);counts.same_origin_frames=0;counts.frame_messages=0;for(const f of document.querySelectorAll('iframe')){try{const d=f.contentDocument;if(d){counts.same_origin_frames++;counts.frame_messages+=d.querySelectorAll(roleSel+','+turnSel+',[data-message-id]').length;}}catch(_){}}return counts;}
function across(s){const scope=validateScope();return roots(scope).flatMap(r=>topLevel(r,s)).filter(e=>eligible(e,scope));}
function manualNodes(){const found=new Map();for(const role of ['user','assistant']){const sel=manual[role];if(!sel)continue;for(const scope of roots(validateScope())){for(const e of topLevel(scope,sel).filter(e=>eligible(e,root()))){if(found.has(e))throw Error('manual_overlap');found.set(e,role);}}}const list=[...found.keys()];if(list.some(e=>list.some(x=>x!==e&&x.contains(e))))throw Error('manual_nested');list.sort((a,b)=>a===b?0:a.compareDocumentPosition(b)&Node.DOCUMENT_POSITION_FOLLOWING?-1:1);return {list,selector:'manual',roles:found};}
function nodes(){if(manual.user||manual.assistant){const m=manualNodes();for(const e of m.list)validateMessageScope(e);return m;}
 const found=new Map();
 function add(e,role){if(!role||found.has(e)||[...found.keys()].some(x=>inside(e,x)||inside(x,e)))return;validateMessageScope(e);found.set(e,role);}
 for(const sel of [userSel,dilSel,selectionSel])for(const e of across(sel))add(e,nativeRole(e));
 for(const e of across(roleSel))add(e,e.getAttribute('data-message-author-role'));
 for(const e of across(turnSel)){const role=e.getAttribute('data-turn')||e.querySelector(roleSel)?.getAttribute('data-message-author-role');if(role==='user'||role==='assistant')add(e,role);}
 for(const e of across('[data-message-id]'))add(e,e.getAttribute('data-message-author-role')||e.closest(turnSel)?.getAttribute('data-turn')||'unknown');
 return {list:[...found.keys()],selector:[...found.keys()].some(e=>nativeRole(e))?'native':[...found.keys()].some(e=>e.matches(roleSel))?'role':[...found.keys()].some(e=>e.matches(turnSel))?'turn_fallback':'message_id',roles:found};}
function composedParent(e){return e.parentElement||e.getRootNode()?.host||null;}
function scrollBox(list){for(let e=list[0]&&composedParent(list[0]);e&&e!==document.body;e=composedParent(e)){if(/auto|scroll|overlay/.test(getComputedStyle(e).overflowY)&&e.scrollHeight>e.clientHeight+4)return e;}
const r=validateScope();return [r,...r.querySelectorAll('div,section')].filter(e=>e.clientHeight>150&&e.scrollHeight>e.clientHeight+4&&/auto|scroll|overlay/.test(getComputedStyle(e).overflowY)&&list.every(x=>inside(x,e))).sort((a,b)=>b.clientHeight-a.clientHeight)[0]||document.scrollingElement||document.documentElement;}
let structuralStats=null, frontierId=null, carriedFrontier=false;
function localWindow(list,rect,viewport){
 const margin=Math.max(400,Math.ceil(viewport*1.5));
 const id=e=>nativeId(e)||e.getAttribute('data-message-id')||e.querySelector('[data-message-id]')?.getAttribute('data-message-id')||e.closest(turnSel)?.getAttribute('data-turn-id');
 const boxes=list.map(e=>({e,r:e.getBoundingClientRect()}));
 const valid=boxes.filter(({r})=>r.width>0&&r.height>0&&r.right>0&&r.left<innerWidth);
 const local=valid.filter(({r})=>r.bottom>=rect.top-margin&&r.top<=rect.bottom+margin);
 const prior=valid.find(x=>frontierId&&id(x.e)===frontierId&&x.r.bottom<rect.top-margin);
 let selected=local,carry=false;
 if(!local.length&&prior){selected=[prior];carry=true;}
 else if(carriedFrontier&&prior&&local.length&&!local.some(x=>id(x.e)===frontierId)){
  const between=valid.some(x=>x!==prior&&x.r.top>prior.r.top&&x.r.top<local[0].r.top);
  if(!between)selected=[prior,...local];
 }
 return {list:selected.map(x=>x.e),carry,deferred:boxes.length-selected.length};
}
function snap(){const {list,selector,roles}=nodes(), s=(!list.length&&lockedScroll?.isConnected)?lockedScroll:scrollBox(list);if(lockedScroll&&s!==lockedScroll)throw Error('scroll_scope_changed');const rect=s===document.scrollingElement?{top:0,bottom:innerHeight}:s.getBoundingClientRect();
 const messages=[], structure={near_viewport:0,offscreen_included:0,excluded_empty:0,excluded_scroll_scope:0,deferred_remote:0};
 // DOM order is reliable within a normal list, but virtualized absolutely positioned
 // items may be recycled out of DOM order. Use viewport geometry, stable on ties.
 // Keep geometric order for positioned virtualized rows; ties retain traversal order.
 list.sort((a,b)=>a.getBoundingClientRect().top-b.getBoundingClientRect().top||(a===b?0:(a.compareDocumentPosition(b)&Node.DOCUMENT_POSITION_DISCONNECTED)?0:(a.compareDocumentPosition(b)&Node.DOCUMENT_POSITION_FOLLOWING)?-1:1));
 const window=localWindow(list,rect,s.clientHeight);structure.deferred_remote=window.deferred;
 for(const [index,e] of window.list.entries()){
 const r=e.getBoundingClientRect();
 if(s!==document.scrollingElement&&s!==document.documentElement&&!inside(e,s)){structure.excluded_scroll_scope++;continue;}
 // A mounted, non-hidden message can establish continuity outside the viewport.
 // Ignore empty shells, not real messages merely because they are far away.
 const payload=(e.innerText||e.textContent||'').trim()||e.querySelector('img,canvas,svg,math,.katex,video,audio,iframe,[download],[data-testid*="attachment"],[data-testid*="file"]');
 if(!payload){structure.excluded_empty++;continue;}
 if(r.width<=0||r.height<=0||r.right<=0||r.left>=innerWidth||r.bottom<rect.top-400||r.top>rect.bottom+400)structure.offscreen_included++;
 else structure.near_viewport++;
 const turn=e.closest(turnSel), raw=turn?.getAttribute('data-testid')||'', n=/^conversation-turn-(\d+)$/.exec(raw);
 const role=roles?.get(e)||nativeRole(e)||e.getAttribute('data-message-author-role')||e.querySelector(roleSel)?.getAttribute('data-message-author-role')||turn?.getAttribute('data-turn')||'unknown';
 const id=nativeId(e)||e.getAttribute('data-message-id')||e.querySelector('[data-message-id]')?.getAttribute('data-message-id')||turn?.getAttribute('data-turn-id')||null;
 const imgs=[...e.querySelectorAll('img')];
 const formulas=topLevel(e,mathSel).map(x=>({latex:x.querySelector('annotation[encoding="application/x-tex"]')?.textContent||x.getAttribute('data-latex')||x.getAttribute('data-tex')||x.querySelector('annotation')?.textContent||null,mathml:(x.matches('math')?x:x.querySelector('math'))?.outerHTML||null,html:x.outerHTML}));
 const clone=e.cloneNode(true);[...clone.querySelectorAll('img')].forEach((x,j)=>x.dataset.cvImage=String(j));[...clone.querySelectorAll('canvas')].forEach((x,j)=>x.dataset.cvCanvas=String(j));for(const bad of clone.querySelectorAll('script,style,button,textarea,input,select, [data-testid="copy-turn-action-button"]'))if(!bad.querySelector('img,canvas,math,.katex'))bad.remove();
 const text=e.innerText||e.textContent||'';
 const images=imgs.map(x=>({src:x.currentSrc||x.src||'',alt:x.alt,width:x.naturalWidth,height:x.naturalHeight,complete:x.complete,decorative:x.naturalWidth<=32&&x.naturalHeight<=32&&/\/s2\/favicons\?/.test(x.currentSrc||x.src||'')}));
 const canvases=[...e.querySelectorAll('canvas')];
 messages.push({id,turn:n?Number(n[1]):null,role:['user','assistant','system','tool','developer'].includes(role)?role:'unknown',index,text,html:clone.outerHTML,formulas,images,counts:{code:e.querySelectorAll('pre').length,tables:e.querySelectorAll('table').length,svg:e.querySelectorAll('svg').length,canvas:canvases.length,links:e.querySelectorAll('a[href]').length,video:e.querySelectorAll('video').length,audio:e.querySelectorAll('audio').length,iframes:e.querySelectorAll('iframe').length,attachments:e.querySelectorAll('[download], [data-testid*="attachment"], [data-testid*="file"]').length},_imgs:imgs,_canvas:canvases});
 }
 if(structuralStats){structuralStats.snapshots++;for(const k of Object.keys(structure))structuralStats[k]+=structure[k];if(structure.offscreen_included)structuralStats.snapshots_with_offscreen++;if(messages.length&&!structure.near_viewport)structuralStats.offscreen_only_snapshots++;}
 return {s,selector,dom_count:list.length,messages,structure,carry:window.carry,state:{top:s.scrollTop,height:s.scrollHeight,viewport:s.clientHeight}};
}
const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),x=>x.toString(16).padStart(2,'0')).join('');
const blob64=blob=>new Promise((res,rej)=>{const f=new FileReader();f.onload=()=>res(String(f.result).split(',')[1]);f.onerror=rej;f.readAsDataURL(blob);});
function canvasBlob(c){return new Promise((res,rej)=>{try{c.toBlob(b=>b?res(b):rej(Error('empty_canvas')),'image/png');}catch(e){rej(e);}});}
async function fetchImage(src,limit){const u=new URL(src,location.href);if(!['https:','blob:','data:'].includes(u.protocol))throw Error('unsupported_scheme');const ctl=new AbortController(),timer=setTimeout(()=>ctl.abort(),8000);
 try{const r=await fetch(u.href,{signal:ctl.signal,credentials:u.origin===location.origin?'same-origin':'omit'});if(!r.ok)throw Error('http_error');const type=(r.headers.get('content-type')||'').split(';')[0].toLowerCase();if(!type.startsWith('image/'))throw Error('not_image');if(Number(r.headers.get('content-length'))>limit)throw Error('too_large');if(!r.body)throw Error('no_body');const reader=r.body.getReader(),chunks=[];let size=0;while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>limit){await reader.cancel();throw Error('too_large');}chunks.push(value);}return new Blob(chunks,{type});}finally{clearTimeout(timer);}}
function imageCanvas(x){if(!x?.naturalWidth||!x.naturalHeight)throw Error('not_loaded');if(x.naturalWidth*x.naturalHeight>32e6)throw Error('too_many_pixels');const c=document.createElement('canvas');c.width=x.naturalWidth;c.height=x.naturalHeight;c.getContext('2d').drawImage(x,0,0);return canvasBlob(c);}
// Only a rendered, fully visible image can be used. Hit testing is a heuristic,
// not a proof of pixel purity. Permit only unpainted same-message overlays.
function transparentOverlay(e,x){
 if(!inside(e,lockedRoot)||!inside(e,x.closest(nativeSel+','+roleSel+','+turnSel+', [data-message-id]')||x.parentElement))return false;
 if(!/^(DIV|SPAN|A|BUTTON|LABEL|SECTION|ARTICLE)$/.test(e.tagName)||e.textContent.trim()||e.querySelector('img,svg,canvas,video,iframe,object,embed,input,textarea'))return false;
 const st=getComputedStyle(e),clear=c=>c==='transparent'||/^rgba\([^)]*,\s*0(?:\.0+)?\)$/.test(c);
 if(!clear(st.backgroundColor)||st.backgroundImage!=='none'||st.boxShadow!=='none'||st.filter!=='none'||st.backdropFilter!=='none'||st.mixBlendMode!=='normal'||st.outlineStyle!=='none')return false;
 for(const side of ['Top','Right','Bottom','Left'])if(parseFloat(st['border'+side+'Width'])>0&&!clear(st['border'+side+'Color']))return false;
 for(const pseudo of ['::before','::after']){const z=getComputedStyle(e,pseudo);if(z.content!=='none'&&z.content!=='normal')return false;}
 return true;
}
function pointStack(px,py,x){
 // Walk open shadow roots on the path of the image; the host alone is not an obstruction.
 const stack=[...document.elementsFromPoint(px,py)];
 for(let j=0;j<stack.length;j++){const h=stack[j];if(h.shadowRoot&&inside(x,h)&&typeof h.shadowRoot.elementsFromPoint==='function'){const inner=h.shadowRoot.elementsFromPoint(px,py).filter(e=>e!==h&&e.getRootNode()===h.shadowRoot);stack.splice(j,0,...inner);j+=inner.length;}}
 return stack;
}
function visibleImageRect(x){
 if(!x?.isConnected||!inside(x,lockedRoot))throw Error('detached');if(!x.complete||!x.naturalWidth||!x.naturalHeight)throw Error('not_loaded');if(document.visibilityState!=='visible')throw Error('page_hidden');if(Math.abs((visualViewport?.scale||1)-1)>0.001)throw Error('viewport_zoom');
 const r=x.getBoundingClientRect(), w=innerWidth,h=innerHeight;
 if(r.width<8||r.height<8||r.width>w||r.height>h)throw Error('image_cannot_fit');
 if(r.left<0||r.top<0||r.right>w||r.bottom>h)throw Error('outside_viewport');
 for(let a=composedParent(x);a;a=composedParent(a)){const st=getComputedStyle(a),b=a.getBoundingClientRect(),left=b.left+a.clientLeft,top=b.top+a.clientTop,right=left+a.clientWidth,bottom=top+a.clientHeight;if(/hidden|clip|auto|scroll|overlay/.test(st.overflowX)&&(r.left<left-1||r.right>right+1))throw Error('ancestor_clip');if(/hidden|clip|auto|scroll|overlay/.test(st.overflowY)&&(r.top<top-1||r.bottom>bottom+1))throw Error('ancestor_clip');}
 for(const fx of [.04,.25,.5,.75,.96])for(const fy of [.04,.25,.5,.75,.96]){const stack=pointStack(r.left+r.width*fx,r.top+r.height*fy,x),at=stack.indexOf(x);if(at<0)throw Error('image_not_hit');if(stack.slice(0,at).some(e=>!transparentOverlay(e,x)))throw Error('occluded');}
 return {x:r.left,y:r.top,width:r.width,height:r.height,viewportWidth:w,viewportHeight:h};
}
async function screenshotImage(x){
 const src=x.currentSrc||x.src,old=host.style.visibility,oldPointer=x.style.getPropertyValue('pointer-events'),oldPriority=x.style.getPropertyPriority('pointer-events');host.style.visibility='hidden';x.style.setProperty('pointer-events','auto','important');
 try{await sleep(90);validateScope();const r=visibleImageRect(x);if(!r)return null;
 let ans;try{ans=await chrome.runtime.sendMessage({kind:'cv06_crop',url:location.href,rect:r});}catch(_){throw Error('transport_error');}validateScope();if(!ans?.ok)throw Error(ans?.reason||'worker_rejected');const after=visibleImageRect(x);
 if(!after||src!==(x.currentSrc||x.src)||Object.keys(r).some(k=>Math.abs(r[k]-after[k])>1))throw Error('geometry_changed');
 if(typeof ans.data!=='string'||!ans.data.startsWith('data:image/png;base64,'))throw Error('invalid_crop');
 return await (await fetch(ans.data)).blob();
 }finally{host.style.visibility=old;if(oldPointer)x.style.setProperty('pointer-events',oldPointer,oldPriority);else x.style.removeProperty('pointer-events');}
}

// Only the exact source of a message image is eligible; no arbitrary origins.
function externalSource(src){try{const u=new URL(src);return u.origin==='https://images.openai.com'&&!u.username&&!u.password&&!u.hash;}catch(_){return false;}}
async function directImage(src){
 validateScope();let ans;try{ans=await chrome.runtime.sendMessage({kind:'cv064_fetch',url:location.href,src});}catch(_){throw Error('transport_error');}validateScope();
 if(!ans?.ok)throw Error(ans?.reason||'worker_api_error');
 if(typeof ans.data!=='string'||!/^data:image\/(png|jpeg|webp|gif|avif|bmp);base64,/.test(ans.data)||ans.data.length>34e6)throw Error('not_image');
 return (await fetch(ans.data)).blob();
}
// Re-render the same loaded URL on an isolated temporary surface. Do not move or
// mutate the original image or expose the surrounding chat in the returned crop.
async function isolatedImage(x,src){
 validateScope();if(!externalSource(src)||!x?.isConnected||!inside(x,lockedRoot)||(x.currentSrc||x.src)!==src||!x.complete||!x.naturalWidth||!x.naturalHeight)throw Error('not_loaded');
 if(document.visibilityState!=='visible')throw Error('page_hidden');if(Math.abs((visualViewport?.scale||1)-1)>0.001)throw Error('viewport_zoom');
 const surface=document.createElement('div'),old=host.style.visibility;surface.style.cssText='all:initial!important;position:fixed!important;inset:0!important;z-index:2147483647!important;display:block!important;pointer-events:auto!important;background:#fff!important;';
 const sr=surface.attachShadow({mode:'open'}),img=document.createElement('img');img.alt='';img.referrerPolicy='no-referrer';img.style.cssText='all:initial;position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);display:block;object-fit:contain;pointer-events:auto;';
 sr.append(img);document.body.append(surface);host.style.visibility='hidden';let timer;
 try{
  await new Promise((resolve,reject)=>{timer=setTimeout(()=>reject(Error('isolated_load_failed')),3500);img.onload=resolve;img.onerror=()=>reject(Error('isolated_load_failed'));img.src=src;if(img.complete&&img.naturalWidth)resolve();});
  clearTimeout(timer);validateScope();if(!x.isConnected||!inside(x,lockedRoot)||(x.currentSrc||x.src)!==src)throw Error('image_source_changed');if(img.naturalWidth!==x.naturalWidth||img.naturalHeight!==x.naturalHeight)throw Error('image_source_changed');
  const scale=Math.min(1,(innerWidth-48)/img.naturalWidth,(innerHeight-48)/img.naturalHeight);img.style.width=img.naturalWidth*scale+'px';img.style.height=img.naturalHeight*scale+'px';
  function rect(){const r=img.getBoundingClientRect();if(!img.isConnected||r.width<8||r.height<8||r.left<0||r.top<0||r.right>innerWidth||r.bottom>innerHeight)throw Error('isolated_geometry');
   for(const fx of [.05,.5,.95])for(const fy of [.05,.5,.95]){const px=r.left+fx*r.width,py=r.top+fy*r.height;if(document.elementFromPoint(px,py)!==surface||sr.elementFromPoint(px,py)!==img)throw Error('isolated_obstructed');}
   return {x:r.left,y:r.top,width:r.width,height:r.height,viewportWidth:innerWidth,viewportHeight:innerHeight};}
  await sleep(120);validateScope();const r=rect();let ans;try{ans=await chrome.runtime.sendMessage({kind:'cv06_crop',url:location.href,rect:r});}catch(_){throw Error('transport_error');}validateScope();if(!ans?.ok)throw Error(ans?.reason||'worker_rejected');const after=rect();if(Object.keys(r).some(k=>Math.abs(r[k]-after[k])>1))throw Error('geometry_changed');
  if(typeof ans.data!=='string'||!ans.data.startsWith('data:image/png;base64,'))throw Error('invalid_crop');return (await fetch(ans.data)).blob();
 }finally{clearTimeout(timer);surface.remove();host.style.visibility=old;}
}
const host=document.createElement('div');host.id=HOST;host.style.cssText='position:fixed;right:16px;top:70px;z-index:2147483647';document.body.append(host);const sh=host.attachShadow({mode:'open'});
sh.innerHTML=`<style>:host{font:14px system-ui;color:#183242}section{background:#fff;border:1px solid #9bb0bb;border-radius:10px;width:335px;max-height:85vh;overflow:auto;padding:15px;box-shadow:0 5px 25px #0003}h3{margin:0 0 8px}p{margin:8px 0;line-height:1.4}button{font:inherit;padding:8px;margin:3px 3px 3px 0;border:1px solid #8b9fab;border-radius:5px;background:#f4f7fa;color:#182b38;cursor:pointer}button:disabled{opacity:.5}#start{background:#183e55;color:white}input[type=number]{width:80px}small{color:#415a67}label{display:block;margin:7px 0}</style><section><h3>ChatVault V1.0.1 (núcleo 0.6.5)</h3><p>Captura local da conversa aberta. Não troque de chat durante a varredura.</p><label><input id="images" type="checkbox" checked> Recuperar imagens e canvas</label><label><input id="visual" type="checkbox"> Recuperar imagem visível por recorte local (se download falhar)</label><label>Passos por direção: <input id="steps" type="number" min="4" max="20000" value="1500"></label><small>Limites: 24 MiB por imagem; 384 MiB de ativos. Use apenas dados autorizados.</small><details id="advanced"><summary>Detecção manual (se houver mensagens ausentes)</summary><p><small>Escolha o bloco inteiro de uma mensagem sua e de uma resposta. Use Subir para incluir texto, fórmulas e imagens. Confira o número de blocos antes de iniciar.</small></p><button id="pickUser">Marcar usuário</button><button id="pickAssistant">Marcar assistente</button><button id="parent" disabled>Subir</button><button id="confirm" disabled>Confirmar bloco</button><button id="cancelPick">Cancelar seleção</button><label>Usuário: <input id="manualUser" type="text" style="width:95%"></label><label>Assistente: <input id="manualAssistant" type="text" style="width:95%"></label><button id="preview">Conferir seleção</button><button id="resetManual">Limpar manual</button><p id="pickStatus"></p></details><p id="status" role="status">Pronto. Atualize a página com F5 antes de iniciar.</p><p id="anchorPreview" hidden style="white-space:pre-wrap;overflow-wrap:anywhere;background:#eef4f7;padding:8px"></p><button id="anchorConfirm" hidden>Confirmar início correto</button><button id="anchorContinue" hidden>Continuar procurando início</button><button id="start">Iniciar</button><button id="stop" disabled>Parar</button><button id="save" disabled>Salvar JSON local</button><button id="close">Fechar</button></section>`;
const $=id=>sh.getElementById(id);let running=false,stop=false,result=null,anchorApproved=false,seekAgain=false;
$('anchorContinue').onclick=()=>{seekAgain=true;$('anchorContinue').disabled=true;$('anchorConfirm').disabled=true;};
$('anchorConfirm').onclick=()=>{anchorApproved=true;$('anchorConfirm').disabled=true;};
let picking=null,selected=null,oldOutline=null;
function clearPick(){if(selected&&oldOutline!==null)selected.style.outline=oldOutline;selected=null;oldOutline=null;picking=null;$('parent').disabled=$('confirm').disabled=true;}
function highlight(e){if(selected&&oldOutline!==null)selected.style.outline=oldOutline;selected=e;oldOutline=e.style.outline;e.style.outline='3px solid #e88a00';$('parent').disabled=!e.parentElement||e.parentElement===root()||e.parentElement===document.body;$('confirm').disabled=false;const n=(e.innerText||'').length;$('pickStatus').textContent=`Bloco ${e.tagName.toLowerCase()}: ${n} caracteres. Suba se estiver incompleto.`;}
function pick(role){if(running)return;clearPick();picking=role;$('pickStatus').textContent='Clique no texto de uma mensagem na conversa, fora do painel.';}
function pickClick(ev){if(!picking||ev.composedPath().includes(host))return;const e=ev.composedPath().find(x=>x instanceof HTMLElement);if(!e||e===document.body||e===document.documentElement||e===root()||(!root()||!inside(e,root())))return;ev.preventDefault();ev.stopImmediatePropagation();highlight(e);}
document.addEventListener('click',pickClick,true);
function candidate(e){const tag=e.tagName.toLowerCase(),classes=[...e.classList].filter(x=>x.length<100&&!/^(active|selected|hover|focus)$/.test(x));let sels=[];for(const a of ['data-turn','data-role','data-author','data-testid','role']){const v=e.getAttribute(a);if(v&&v.length<100&&!/[0-9]{2,}/.test(v))sels.push(tag+'['+a+'='+CSS.escape(v)+']');}if(classes.length)sels.push(tag+classes.map(x=>'.'+CSS.escape(x)).join(''));for(const c of classes)sels.push(tag+'.'+CSS.escape(c));return sels[0]||tag;}
function readManual(){manual={user:$('manualUser').value.trim(),assistant:$('manualAssistant').value.trim()};if(manual.user||manual.assistant){if(!manual.user||!manual.assistant)throw Error('manual_requires_two_roles');const n=manualNodes();if(!n.list.length||!n.list.some(e=>n.roles.get(e)==='user')||!n.list.some(e=>n.roles.get(e)==='assistant'))throw Error('manual_missing_role');return n;}return nodes();}
$('pickUser').onclick=()=>pick('user');$('pickAssistant').onclick=()=>pick('assistant');$('parent').onclick=()=>{if(selected?.parentElement&&!$('parent').disabled)highlight(selected.parentElement);};$('confirm').onclick=()=>{if(!selected||!picking)return;const id=picking==='user'?'manualUser':'manualAssistant';$(id).value=candidate(selected);clearPick();$('pickStatus').textContent='Seletor preenchido. Marque o outro papel e confira.';};$('cancelPick').onclick=()=>{clearPick();$('pickStatus').textContent='Seleção cancelada.';};$('resetManual').onclick=()=>{clearPick();$('manualUser').value=$('manualAssistant').value='';manual={user:'',assistant:''};$('pickStatus').textContent='Modo automático.';};$('preview').onclick=()=>{try{const n=readManual();const u=n.list.filter(e=>n.roles?.get(e)==='user').length,a=n.list.filter(e=>n.roles?.get(e)==='assistant').length;$('pickStatus').textContent=n.selector==='manual'?`Encontrados: ${u} usuário / ${a} assistente. Compare com as mensagens visíveis.`:`Automático: ${n.list.length} blocos.`;}catch(e){$('pickStatus').textContent='Seleção inválida: '+e.message+'. Ajuste os blocos ou limpe.';}};
$('close').onclick=()=>{if(!running){clearPick();document.removeEventListener('click',pickClick,true);host.remove();}};$('stop').onclick=()=>{stop=true;$('status').textContent='Encerrando e preservando captura parcial...';};
function saveResult(filename){if(!result)return;const blob=new Blob([JSON.stringify(result)],{type:'application/json'}),url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download=filename||'CHATVAULT_CAPTURA_'+result.created.replace(/[:.]/g,'-')+'.json';document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),60000);}
$('save').onclick=()=>saveResult();
$('start').onclick=async()=>{
 if(running)return;clearPick();frontierId=null;carriedFrontier=false;lockedRoot=null;lockedUrl=null;lockedScroll=null;lastObservedUrl=null;navigationStats={accepted_url_changes:0,rejected_url_changes:0};anchorApproved=false;seekAgain=false;try{if($('manualUser').value.trim()||$('manualAssistant').value.trim())readManual();else manual={user:'',assistant:''};}catch(e){$('status').textContent='Seleção inválida: '+e.message;return;}running=true;stop=false;result=null;$('start').disabled=$('save').disabled=$('close').disabled=true;$('stop').disabled=false;$('images').disabled=$('visual').disabled=$('steps').disabled=true;$('advanced').style.pointerEvents='none';$('advanced').inert=true;
 const initial=location.href, enabled=$('images').checked, visualEnabled=enabled&&$('visual').checked, maxSteps=Math.max(4,Math.min(20000,Number($('steps').value)||1500)), maxImage=24*1024*1024,maxTotal=384*1024*1024;
 const messages=new Map(),assets=new Map(),cache=new Map(),edges=new Set(),trace=[],errors=[],boundaries={top:false,bottom:false};const externalRecovery={direct_attempts:0,direct_successes:0,isolated_attempts:0,isolated_successes:0,direct_reasons:{}};const directSeen=new Set(),isolatedSeen=new Set();let bytes=0,collisions=0,changes=0,initialScroll=null,initialTop=0,stage='initial',failure=null,initialProbe={},finalProbe={},fresh=false,anchorConfirmed=false,orderGaps=0,previousKeys=[],firstKey=null,lastKey=null,visualAttempts=0,visualSuccess=0,discardedDuringSeek=0,seekPasses=0,seekSamples=0,gapRecoveries=0,gapAttempts=0,emptyRetries=0,visualReasons={},visualLocations=new Map(),visualRevisit={targets:0,attempts:0,successes:0,not_found:0,skipped:0};structuralStats={snapshots:0,near_viewport:0,offscreen_included:0,excluded_empty:0,excluded_scroll_scope:0,snapshots_with_offscreen:0,offscreen_only_snapshots:0,deferred_remote:0};
 function visualReason(code){const allowed=['detached','not_loaded','page_hidden','page_unfocused','viewport_zoom','outside_viewport','ancestor_clip','occluded','transport_error','worker_rejected','geometry_changed','invalid_crop','worker_busy','sender_invalid','rect_invalid','tab_changed','scale_mismatch','crop_bounds','too_large','total_budget','permission_denied','capture_rate_limit','worker_api_error','window_unfocused','image_source_changed','image_cannot_fit','image_not_hit','isolated_load_failed','isolated_geometry','isolated_obstructed'];const k=allowed.includes(code)?code:'unknown';visualReasons[k]=(visualReasons[k]||0)+1;}
 async function store(blob,method){if(blob.size>maxImage)return {status:'too_large'};const digest=await sha(await blob.arrayBuffer());if(!assets.has(digest)){if(bytes+blob.size>maxTotal)return {status:'total_budget'};assets.set(digest,{sha256:digest,mime:blob.type,bytes:blob.size,data:await blob64(blob)});bytes+=blob.size;}return {status:'ok',sha256:digest,method};}
 async function recover(i,x){
 if(i.decorative)return {status:'decorative'};if(!enabled)return {status:'disabled'};if(!i.src)return {status:'no_src'};
 const old=cache.get(i.src);if(old?.status==='ok')return old;let r=old||{status:'not_loaded',attempts:0};
 if((r.attempts||0)<2&&((r.attempts||0)===0||(x?.isConnected&&(x.currentSrc||x.src)===i.src&&x.complete&&x.naturalWidth))){const attempts=(r.attempts||0)+1;try{r=await store(await fetchImage(i.src,maxImage),'original_fetch');}catch(e){try{if(!x?.isConnected||(x.currentSrc||x.src)!==i.src)throw Error('image_source_changed');r=await store(await imageCanvas(x),'canvas_fallback');}catch(_){r={status:x?.complete&&x.naturalWidth?'unavailable_or_cors':'not_loaded'};}}r.attempts=attempts;}
 // Try the optional narrowly scoped worker download once per distinct URL.
 if(r.status!=='ok'&&r.status!=='total_budget'&&externalSource(i.src)&&!directSeen.has(i.src)){
  directSeen.add(i.src);externalRecovery.direct_attempts++;try{const v=await store(await directImage(i.src),'extension_fetch');if(v.status==='ok'){r={...v,attempts:r.attempts};externalRecovery.direct_successes++;}else throw Error(v.status);}catch(e){validateScope();const k=['permission_denied','sender_invalid','source_invalid','tab_changed','http_error','not_image','too_large','decode_failed','fetch_error','transport_error','worker_api_error','total_budget'].includes(e.message)?e.message:'unknown';externalRecovery.direct_reasons[k]=(externalRecovery.direct_reasons[k]||0)+1;}
 }
 // Attempt the isolated surface while the source message is still mounted.
 if(visualEnabled&&r.status!=='ok'&&r.status!=='total_budget'&&externalSource(i.src)&&x?.isConnected&&(x.currentSrc||x.src)===i.src&&x.complete&&x.naturalWidth&&!isolatedSeen.has(i.src)){
  isolatedSeen.add(i.src);externalRecovery.isolated_attempts++;visualAttempts++;try{const v=await store(await isolatedImage(x,i.src),'isolated_crop');if(v.status==='ok'){r={...v,attempts:r.attempts};externalRecovery.isolated_successes++;visualSuccess++;}else visualReason(v.status);}catch(e){validateScope();visualReason(e.message);}
 }
 // Do not retry screenshots of images outside the viewport until they become visible.
 if(visualEnabled&&r.status!=='ok'&&x?.isConnected&&(x.currentSrc||x.src)===i.src&&x?.complete&&x.naturalWidth&&x.naturalHeight&&r.status!=='total_budget'&&(r.visualAttempts||old?.visualAttempts||0)<3){
 const prior=r.visualAttempts||old?.visualAttempts||0;const rect=x.getBoundingClientRect();if(rect.top>=0&&rect.bottom<=innerHeight&&rect.left>=0&&rect.right<=innerWidth){
 visualAttempts++;r.visualAttempts=prior+1;try{const b=await screenshotImage(x);if(b){const v=await store(b,'visible_crop');if(v.status==='ok'){r={...v,attempts:r.attempts,visualAttempts:prior+1};visualSuccess++;}else visualReason(v.status);}else visualReason('worker_rejected');}catch(e){validateScope();visualReason(e.message);}
 }}cache.set(i.src,r);return r;
 }
 async function messageKey(m){return m.id?'id:'+m.id:m.turn!==null?'turn:'+m.turn+':'+m.role:'hash:'+await sha(new TextEncoder().encode(m.role+'\n'+m.text+'\n'+m.html));}
 async function record(s,d){validateScope();const keys=await Promise.all(s.messages.map(messageKey));
 if(new Set(keys).size!==keys.length){collisions++;throw Error('snapshot_collision');}
 if(previousKeys.length&&keys.length&&!keys.some(k=>previousKeys.includes(k))){orderGaps++;throw Error('order_gap');}
 for(const [idx,m] of s.messages.entries()){const key=keys[idx];
 const imgs=m._imgs,canvases=m._canvas;delete m._imgs;delete m._canvas;
 for(let j=0;j<m.images.length;j++){
  const i=m.images[j],x=imgs[j];i.capture=await recover(i,x);
  // Record only a local position hint; do not move the structural scan.
  if(visualEnabled&&i.src&&!i.decorative&&i.capture.status!=='ok'&&x?.isConnected){const r=x.getBoundingClientRect(),score=Math.abs((r.top+r.bottom)/2-innerHeight/2),old=visualLocations.get(i.src);if(!old||score<old.score)visualLocations.set(i.src,{key,top:s.state.top,score});}
 }
 m.canvas_captures=[];for(const c of canvases){let r={status:'disabled'};if(enabled){try{r=c.width*c.height>32e6?{status:'too_many_pixels'}:await store(await canvasBlob(c),'canvas');}catch(e){r={status:'canvas_unavailable'};}}m.canvas_captures.push(r);}
 validateScope();const old=messages.get(key);if(old&&old.text!==m.text)changes++;if(old){for(let j=0;j<m.images.length;j++){const prior=old.images.find(i=>i.src===m.images[j].src);if(prior?.capture.status==='ok'&&m.images[j].capture.status!=='ok')m.images[j].capture=prior.capture;}}
 const quality=x=>x.text.length+x.html.length+1000*x.images.filter(i=>i.capture.status==='ok').length+1000*x.formulas.length;
 if(!old||quality(m)>=quality(old))messages.set(key,m);
 else {for(const i of old.images){const better=m.images.find(x=>x.src===i.src&&x.capture.status==='ok');if(better&&i.capture.status!=='ok')i.capture=better.capture;}for(let j=0;j<old.canvas_captures.length;j++){if(old.canvas_captures[j].status!=='ok'&&m.canvas_captures[j]?.status==='ok'&&old.html===m.html)old.canvas_captures[j]=m.canvas_captures[j];}}
 }
 if(keys.length){frontierId=s.messages[s.messages.length-1].id;carriedFrontier=s.carry;if(!firstKey)firstKey=keys[0];lastKey=keys[keys.length-1];previousKeys=keys;}
 for(let j=1;j<keys.length;j++)if(keys[j]!==keys[j-1])edges.add(JSON.stringify([keys[j-1],keys[j]]));
 trace.push({direction:d,state:s.state,dom_count:s.dom_count,captured:keys.length,total:messages.size,selector:s.selector,structure:s.structure,keys});
 }
 try{
 stage='detect';lockedUrl=initial;lastObservedUrl=initial;if(batch?.expectedUrl&&!sameConversation(batch.expectedUrl,initial))throw Error('page_changed');initialProbe=probe();fresh=freshNavigation();if(!fresh)throw Error('reload_required');lockedRoot=validateScope();let start=snap();for(let retry=0;!start.messages.length&&retry<5&&!stop;retry++){$('status').textContent='Procurando mensagens...';await sleep(800);start=snap();}
 initialScroll=start.s;lockedScroll=start.s;initialTop=start.s.scrollTop;if(!start.dom_count)throw Error('no_messages');
 // Discovery only. Require a quiet interval and compare first/last IDs, not just DOM size.
 let seekBudget=maxSteps,confirmed=null;
 while(!anchorConfirmed&&!stop){
  stage='seek_top';seekPasses++;boundaries.top=false;let stableSince=0,prev='',atTop=null;
  while(seekBudget>0&&!stop){
   seekBudget--;seekSamples++;validateScope();const s=snap(),{top,height,viewport}=s.state;discardedDuringSeek+=s.dom_count;
   const ks=await Promise.all(s.messages.map(messageKey));const sig=JSON.stringify([Math.round(top),height,viewport,ks]);
   if(top<=2&&ks.length&&sig===prev){if(!stableSince)stableSince=Date.now();}else stableSince=0;prev=sig;
   $('status').textContent=`Localizando início | amostra ${seekSamples} | estabilização ${stableSince?Math.floor((Date.now()-stableSince)/1000):0}/5 s`;
   if(stableSince&&Date.now()-stableSince>=5000){atTop=s;break;}
   // Nudge at provisional top to trigger lazy loaders without reloading the page.
   if(top<=2&&height>viewport+5&&seekSamples%4===0){s.s.scrollTop= Math.min(32,height-viewport);await sleep(100);}
   s.s.scrollTop=Math.max(0,top-Math.max(100,Math.floor(viewport*.85)));await sleep(top<=2?650:300);
  }
  if(stop)throw Error('stopped_before_anchor');if(!atTop)throw Error('top_not_reached');
  stage='anchor';const anchorKey=await messageKey(atTop.messages[0]);anchorApproved=false;seekAgain=false;batchAnchorMethod='human';
  $('anchorPreview').textContent='Confira se esta é a PRIMEIRA mensagem do chat correto:\n'+atTop.messages[0].role+' — '+(atTop.messages[0].text||'[mensagem visual]').slice(0,300);
  $('anchorPreview').hidden=$('anchorConfirm').hidden=$('anchorContinue').hidden=false;$('anchorConfirm').disabled=$('anchorContinue').disabled=false;
  $('status').textContent='Confirme somente o início real. Se estiver incorreto, continue procurando sem F5.';
  if(batch?.mode==='experimental'&&atTop.messages[0].role==='user'&&anchorKey.startsWith('id:')){
   $('status').textContent='Lote experimental: verificando novamente o início (sem confirmação humana).';
   await sleep(1500);validateScope();const check=snap();
   if(!stop&&!seekAgain&&!anchorApproved&&check.state.top<=2&&check.messages.length&&await messageKey(check.messages[0])===anchorKey){anchorApproved=true;batchAnchorMethod='experimental';}
  }
  while(!anchorApproved&&!seekAgain&&!stop){validateScope();await sleep(200);}

  $('anchorPreview').hidden=$('anchorConfirm').hidden=$('anchorContinue').hidden=true;
  if(stop)throw Error('stopped_before_anchor');if(seekAgain)continue;
  confirmed=snap();if(confirmed.state.top>2||!confirmed.messages.length||await messageKey(confirmed.messages[0])!==anchorKey){$('status').textContent='Início mudou; verificando novamente.';continue;}
  anchorConfirmed=true;boundaries.top=true;
 }
 // Do not commit speculative snapshots. Backtrack, halve step and wait for overlap.
 let lastValid=null,stable=0,prev='',stride=null,gapMark=-1,gapStalls=0;
 async function candidate(){const s=snap();const keys=await Promise.all(s.messages.map(messageKey));return {s,keys};}
 function overlaps(keys){return keys.length&&(!previousKeys.length||keys.some(k=>previousKeys.includes(k)));}
 async function recoverGap(bad){
   if(!lastValid)throw Error('empty_boundary');if(gapMark===messages.size)gapStalls++;else{gapMark=messages.size;gapStalls=0;}if(gapStalls>=4){orderGaps++;throw Error('order_gap');}const base=lastValid.state.top,viewport=lastValid.state.viewport;
   // Retry same position first: virtualizer may be temporarily empty.
   for(const delay of [500,1000,1800]){if(stop)return null;emptyRetries++;await sleep(delay);validateScope();const q=await candidate();if(overlaps(q.keys)){gapRecoveries++;return q.s;}}
   const distance=Math.max(8,bad.state.top-base);let step=Math.min(stride||viewport*.62,distance);
   for(let attempt=0;attempt<7&&!stop;attempt++){
    gapAttempts++;step=Math.max(8,Math.floor(step/2));$('status').textContent=`Recuperando continuidade | tentativa ${attempt+1}/7 | passo ${step}px | ${messages.size} mensagens preservadas`;
    lockedScroll.scrollTop=Math.max(0,base-(attempt>=3?Math.min(viewport*.5,(attempt-2)*viewport*.12):0));await sleep(500+attempt*300);validateScope();
    const back=await candidate();if(!overlaps(back.keys))continue;
    lockedScroll.scrollTop=base+step;await sleep(650+attempt*350);validateScope();const q=await candidate();
    if(overlaps(q.keys)&&q.s.state.top>base+1){stride=step;gapRecoveries++;return q.s;}
   }
   if(stop)return null;orderGaps++;throw Error('order_gap');
 }
 for(let k=0;k<maxSteps&&!stop;k++){
  stage='snapshot';let q=k===0?{s:confirmed,keys:await Promise.all(confirmed.messages.map(messageKey))}:await candidate(),s=q.s;
  if(!overlaps(q.keys)){stage='recover_gap';s=await recoverGap(s);if(!s)break;}
  stage='record';await record(s,1);lastValid={state:s.state};
  stage='scroll';const {top,height,viewport}=s.state,end=top+viewport>=height-3;const sig=JSON.stringify([Math.round(top),height,viewport,messages.size,s.dom_count,previousKeys]);stable=end&&sig===prev?stable+1:0;prev=sig;
  $('status').textContent=`Descendo | passo ${k+1} | ${messages.size} mensagens | ${(bytes/1048576).toFixed(1)} MiB | ${visualSuccess} recortes | ${gapRecoveries} recuperações`;
  if(stable>=5){if(s.carry)throw Error('empty_boundary');boundaries.bottom=true;if(![...messages.values()].some(m=>m.role==='user')||![...messages.values()].some(m=>m.role==='assistant'))throw Error('missing_interlocutor');break;}
  if(!stop){const normal=Math.max(40,Math.floor(viewport*.62));stride=Math.min(normal,Math.max(8,Math.ceil((stride||normal)*1.25)));s.s.scrollTop=top+stride;await sleep(end?850:350);}
 }

 // Visual-only revisit after structural completion; never call record() here.
 if(visualEnabled&&boundaries.bottom&&!stop){
  stage='visual_revisit';
  const pending=[...visualLocations].filter(([src])=>cache.get(src)?.status!=='ok'&&cache.get(src)?.status!=='total_budget').sort((a,b)=>b[1].top-a[1].top);
  visualRevisit.targets=pending.length;
  async function locate(src,key){const n=nodes();for(const e of n.list){const id=nativeId(e)||e.getAttribute('data-message-id')||e.querySelector('[data-message-id]')?.getAttribute('data-message-id')||e.closest(turnSel)?.getAttribute('data-turn-id');if(key!=='id:'+id)continue;const x=[...e.querySelectorAll('img')].find(i=>(i.currentSrc||i.src)===src);if(x)return x;}return null;}
  for(const [index,[src,hint]] of pending.entries()){if(stop)break;validateScope();if(!hint.key.startsWith('id:')){visualRevisit.skipped++;continue;}
   $('status').textContent=`Recuperação visual | ${index+1}/${pending.length} | ${visualRevisit.successes} recuperadas nesta etapa`;
   lockedScroll.scrollTop=hint.top;await sleep(350);validateScope();let x=await locate(src,hint.key);if(!x){await sleep(650);validateScope();x=await locate(src,hint.key);}if(!x){visualRevisit.not_found++;continue;}
   // Reposition only in this isolated phase. Never use cropped fragments as a full image.
   x.scrollIntoView({block:'center',inline:'center',behavior:'instant'});await sleep(250);validateScope();x=await locate(src,hint.key);
   if(!x){visualRevisit.not_found++;continue;}
   visualRevisit.attempts++;let r=cache.get(src)||{status:'not_loaded',attempts:0};visualAttempts++;r.visualAttempts=(r.visualAttempts||0)+1;
   try{const ext=externalSource(src);if(ext)externalRecovery.isolated_attempts++;const blob=await (ext?isolatedImage(x,src):screenshotImage(x)),v=await store(blob,ext?'isolated_crop':'visible_crop');if(v.status==='ok'){r={...v,attempts:r.attempts,visualAttempts:r.visualAttempts};cache.set(src,r);visualSuccess++;visualRevisit.successes++;if(ext)externalRecovery.isolated_successes++;}else visualReason(v.status);}catch(e){validateScope();visualReason(e.message);}
  }
  // Preserve the structural snapshot exactly, change only recovery references.
  for(const m of messages.values())for(const i of m.images){const v=cache.get(i.src);if(!i.decorative&&i.capture.status!=='ok'&&v?.status==='ok')i.capture=v;}
 }
 }
 catch(e){errors.push(['no_messages','page_changed','ambiguous_scope','no_visible_scope','scope_changed','scroll_scope_changed','reload_required','top_not_reached','anchor_changed','stopped_before_anchor','snapshot_collision','order_gap','empty_boundary','message_scope_changed','missing_interlocutor'].includes(e.message)?e.message:'capture_error');failure={stage,name:e.name||'Error',detail:String(e.message||e).slice(0,500)};}
 finally{$('anchorPreview').hidden=$('anchorConfirm').hidden=$('anchorContinue').hidden=true;try{finalProbe=probe();}catch(_){}if((location.href===initial||sameConversation(location.href,initial))&&initialScroll?.isConnected)initialScroll.scrollTop=initialTop;result={schema:'chatvault.capture',version:VERSION,created:new Date().toISOString(),source:{url:initial,title:document.title},messages:[...messages].map(([key,m])=>({key,...m})),edges:[...edges].map(e=>JSON.parse(e)),assets:[...assets.values()],trace,boundaries,stopped:stop,errors,diagnostic:{initialProbe,finalProbe,failure,manualUsed:!!(manual.user||manual.assistant),scopeLocked:!!lockedRoot,scopeViolation:errors.some(x=>['page_changed','ambiguous_scope','no_visible_scope','scope_changed','scroll_scope_changed','anchor_changed','message_scope_changed'].includes(x)),freshNavigation:fresh,anchorConfirmed,orderGaps,visualEnabled,visualAttempts,visualSuccess,discardedDuringSeek,seekPasses,seekSamples,gapRecoveries,gapAttempts,emptyRetries,visualReasons,visualRevisit,externalRecovery,structuralStats,navigationStats,firstKey,lastKey},collisions,changes,limits:{maxSteps,maxImage,maxTotal},completeness_proven:false};lockedRoot=null;lockedUrl=null;lockedScroll=null;running=false;$('start').disabled=$('close').disabled=$('images').disabled=$('visual').disabled=$('steps').disabled=false;$('stop').disabled=true;$('save').disabled=false;$('advanced').style.pointerEvents='';$('advanced').inert=false;$('status').textContent=`${stop||errors.length||!boundaries.top||!boundaries.bottom?'Captura parcial':'Varredura concluída'}: ${messages.size} mensagens. ${failure?'Falha em '+failure.stage+': '+failure.detail+'. '+(['ambiguous_scope','no_visible_scope','scope_changed','reload_required','anchor_changed','scroll_scope_changed'].includes(failure.detail)?'Atualize a aba (F5) e tente novamente. ':''):''}Salve o JSON local.`;}
 if(batch&&result){
  result.batch={version:'0.7.0',attempt:batch.attempt,anchor_method:batchAnchorMethod,project:batch.project||''};
  const complete=!!(result.messages.length&&result.boundaries.top&&result.boundaries.bottom&&!result.stopped&&!result.errors.length&&!result.collisions&&!result.diagnostic.orderGaps&&!result.diagnostic.scopeViolation&&result.diagnostic.anchorConfirmed);
  try{const ack=await chrome.runtime.sendMessage({kind:'cv07_result',attempt:batch.attempt,url:result.source.url,complete,count:result.messages.length,anchorMethod:batchAnchorMethod});if(ack?.ok)saveResult(ack.filename);else $('status').textContent+=' Fila pausada; salve manualmente.';}catch(_){$('status').textContent+=' Fila indisponível; salve manualmente.';}
 }
};
if(batch){$('images').checked=true;$('visual').checked=batch.visual!==false;$('steps').value=batch.steps||1500;$('status').textContent='ChatVault V1.0.1 — lote '+batch.mode;setTimeout(()=>$('start').click(),300);}
})();
