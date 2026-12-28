(()=>{
const host=location.hostname,meet=host==="meet.google.com",zoom=/(^|\.)zoom\.(us|com)$/.test(host);
const selector=meet?'[data-is-muted],button[aria-label],[role="button"][aria-label],[data-tooltip]':zoom?'.footer__leave-btn,.leave-meeting-options__btn,#wc-footer button,.footer-button-base__button,button[aria-label],button[title]':'#hangup-button,[data-tid="call-hangup"],[data-tid="hangup-button"],[data-tid="call-end"],button[aria-label],[role="button"][aria-label]';
function live(){
 if(meet&&!/^\/[a-z]{3}-[a-z]{4}-[a-z]{3}\/?$/i.test(location.pathname))return false;
 if(zoom&&!/\/(wc|webclient)(\/|$)/i.test(location.pathname))return false;
 let leave=false,controls=false;
 for(const b of document.querySelectorAll(selector)){
 if(!b.getClientRects().length||b.closest('[aria-hidden="true"],[hidden]')||getComputedStyle(b).visibility==='hidden')continue;
 const label=['aria-label','title','data-tooltip'].map(a=>b.getAttribute(a)||'').join(' ').trim().toLowerCase();
 const key=b.id+' '+(b.getAttribute('data-tid')||'');
 const z=zoom&&b.matches('.footer__leave-btn,.leave-meeting-options__btn');
 if(z||(!meet&&!zoom&&/\b(hangup-button|call-hangup|call-end)\b/.test(key))||/^(leave call|leave meeting|leave the meeting|hang up|salir de la llamada|abandonar la llamada|colgar|salir de la reuni[oó]n|abandonar la reuni[oó]n|sair da chamada|sair da reuni[aã]o|desligar)(?:$|[ (])/i.test(label)||(!meet&&/^(abandonar|salir|leave|sair)(?:$| \()/.test(label)))leave=true;
 if(b.hasAttribute('data-is-muted')||/micr[oó]f|microphone|mute|silenciar|c[aá]mara|camera|câmera|start video|stop video|iniciar v[ií]deo|detener v[ií]deo|reactivar audio|activar audio/.test(label)||/\b(microphone-button|camera-button|toggle-mute)\b/.test(key)||zoom&&b.matches('#wc-footer .footer-button-base__button:not(.footer__leave-btn)'))controls=true;
 if(leave&&controls)return true;
 }
 return false;
}
let port=null,last=false,since=0,enabled=false,observer,timer,queued=false;
let toast,hide;
function notice(s){
 const label={recording:"Grabando con VozLocal · Avisá a los participantes",busy:"VozLocal está ocupada. Aún no graba.",manual:"VozLocal · Grabación manual",paused:"VozLocal · Grabación automática detenida",audio:"VozLocal · Revisá los dispositivos",closed:"Abrí VozLocal 8 para grabar",error:"VozLocal · Revisá la conexión con Windows",other:"VozLocal · Otra sesión está activa"}[s];
 if(!label||s===notice.last)return;
 notice.last=s;toast?.remove();clearTimeout(hide);
 toast=document.createElement("div");toast.setAttribute("role","status");
 toast.style.cssText="position:fixed;top:14px;left:50%;transform:translateX(-50%);background:#141a23;color:#fff;border:1px solid #65efc8;padding:10px 18px;border-radius:28px;font:14px system-ui;z-index:2147483647;pointer-events:none";
 toast.textContent=label;document.documentElement.append(toast);
 hide=setTimeout(()=>toast.remove(),6500);
}
function close(){notice.last=null;toast?.remove();if(port){const p=port;port=null;p.disconnect()}}
function scan(){
 if(!enabled)return;
 const now=Date.now(),hit=live();
 if(hit!==last){last=hit;since=now}
 if(hit&&!port&&now-since>=1200){
 try{const p=chrome.runtime.connect({name:"in-call"});port=p;p.onMessage.addListener(notice);p.onDisconnect.addListener(()=>{void chrome.runtime.lastError;if(port===p)port=null})}catch{set(false)}
 }
 if(!hit&&port&&now-since>=4200)close();
}
function set(on){
 enabled=!!on;clearInterval(timer);observer?.disconnect();last=false;
 if(!enabled){close();return}
 observer=new MutationObserver(()=>{if(!queued){queued=true;setTimeout(()=>{queued=false;scan()},750)}});
 observer.observe(document.documentElement,{subtree:true,childList:true,attributes:true,attributeFilter:['aria-label','aria-hidden','hidden']});
 timer=setInterval(scan,1500);scan()
}
chrome.storage.local.get('enabled').then(x=>set(x.enabled));
chrome.storage.onChanged.addListener((c,area)=>{if(area==='local'&&c.enabled)set(c.enabled.newValue)});
addEventListener('pagehide',()=>set(false));
addEventListener('pageshow',e=>{if(e.persisted)chrome.storage.local.get('enabled').then(x=>set(x.enabled))});
})();
