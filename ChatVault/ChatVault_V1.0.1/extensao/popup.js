async function openPanel(){
 const status=document.getElementById('status');
 try{const [tab]=await chrome.tabs.query({active:true,currentWindow:true}); const u=new URL(tab.url);
 if(u.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(u.hostname)||!/(?:^|\/)c\/[^/]+/.test(u.pathname))throw new Error('Abra uma conversa individual do ChatGPT antes de iniciar.');
 await chrome.scripting.executeScript({target:{tabId:tab.id},files:['capture.js']});window.close();
 }catch(e){status.textContent=e.message;}
}

document.getElementById('open').onclick=openPanel;
document.getElementById('direct').onclick=async()=>{try{await chrome.permissions.request({origins:['https://images.openai.com/*']});}catch(e){document.getElementById('status').textContent='Permissão opcional indisponível; use o painel normal.';return;}await openPanel();};

// Discover rendered links only, never call private endpoints or enumerate hidden history.
document.getElementById('batch').onclick=async()=>{let items=[];try{const [tab]=await chrome.tabs.query({active:true,currentWindow:true});const u=new URL(tab.url);if(u.protocol==='https:'&&['chatgpt.com','chat.openai.com'].includes(u.hostname)){const [r]=await chrome.scripting.executeScript({target:{tabId:tab.id},func:()=>[...document.querySelectorAll('a[href]')].filter(a=>a.getClientRects().length).map(a=>({url:a.href,title:(a.innerText||a.getAttribute('aria-label')||'').trim()})).concat([{url:location.href,title:document.title}])});items=r.result||[];}}catch(_){}await chrome.storage.local.set({cv07_discovered:makeJobs(items).slice(0,500)});await chrome.tabs.create({url:chrome.runtime.getURL('batch.html')});window.close();};
