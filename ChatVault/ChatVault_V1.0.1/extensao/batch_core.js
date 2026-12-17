'use strict';
// Pure queue helpers, also executed by Node tests.
function chatURL(value){try{const u=new URL(value);if(u.protocol!=='https:'||!['chatgpt.com','chat.openai.com'].includes(u.hostname)||u.username||u.password||u.port||!/^\/(?:g\/[^/]+\/)?c\/[A-Za-z0-9_-]+\/?$/.test(u.pathname))return null;return u.origin+u.pathname.replace(/\/$/,'');}catch(_){return null;}}
function chatIdentity(value){const u=chatURL(value);return u?u.split('/').pop():null;}
function sameChat(a,b){const x=chatURL(a),y=chatURL(b);return !!(x&&y&&new URL(x).origin===new URL(y).origin&&chatIdentity(x)===chatIdentity(y));}
function makeJobs(items){const seen=new Set(),jobs=[];for(const x of items){const url=chatURL(x.url),id=chatIdentity(url);if(!url||seen.has(id))continue;seen.add(id);jobs.push({url,title:String(x.title||id).slice(0,200),project:String(x.project||'').slice(0,100),status:'pending'});}return jobs;}
function filenameFor(attempt){if(!/^[a-f0-9-]{36}$/.test(attempt))throw Error('invalid_attempt');return 'CHATVAULT_LOTE_'+attempt+'.json';}
function matchDownload(item,attempt){return !!(item&&typeof item.filename==='string'&&item.filename.split(/[\\/]/).pop()===filenameFor(attempt));}
function nextIndex(q){return q.jobs.findIndex(j=>j.status==='pending');}
function settledState(j,item){if(!matchDownload(item,j.attempt))return null;if(item.state==='interrupted')return 'failed';if(item.state!=='complete'||item.exists===false||!(item.fileSize>0||item.bytesReceived>0))return null;return j.complete?'captured':'partial';}
if(typeof module!=='undefined')module.exports={chatURL,chatIdentity,sameChat,makeJobs,filenameFor,matchDownload,nextIndex,settledState};
