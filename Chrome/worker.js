const host="ar.vozlocal.bridge";
let calls=new Set(),port=null,clock,id,mode="idle",retry=0;
const badges={idle:"",recording:"REC",paused:"OFF",busy:"...",manual:"MAN",audio:"!",closed:"!",error:"!",other:"!"};
function show(s){
 mode=s;chrome.action.setBadgeText({text:badges[s]??"!"});
 chrome.action.setBadgeBackgroundColor({color:s==="recording"?"#c03943":"#146862"});
 for(const p of calls)try{p.postMessage(s)}catch{}
}
function tick(){
 if(!calls.size)return;
 if(!port){
 const p=chrome.runtime.connectNative(host);port=p;
 p.onMessage.addListener(s=>{if(port===p)show(s)});
 p.onDisconnect.addListener(()=>{void chrome.runtime.lastError;if(port===p){port=null;show("error")}});
 }
 try{port.postMessage("on "+id)}catch{port=null;show("error")}
}
function end(){
 clearInterval(clock);
 if(port){
 const p=port;port=null;
 try{p.postMessage("off "+id)}catch{}
 setTimeout(()=>p.disconnect(),1000)
 }
 show("idle")
}
chrome.runtime.onConnect.addListener(p=>{
 if(p.name!=="in-call"||!p.sender.tab)return;
 let gone=false;
 p.onDisconnect.addListener(()=>{gone=true;if(calls.delete(p)&&!calls.size)end()});
 chrome.storage.local.get('enabled').then(({enabled})=>{
 if(gone||!enabled)return;
 calls.add(p);
 if(calls.size===1){id=crypto.randomUUID().replaceAll("-","");tick();clock=setInterval(tick,3000)}
 })
});
chrome.storage.onChanged.addListener((c,area)=>{
 if(area==="local"&&c.enabled&&!c.enabled.newValue){for(const p of calls)p.disconnect();calls.clear();end()}
});
chrome.runtime.onMessage.addListener((m,s,send)=>{
 if(m!=="status")return;
 if(calls.size){send(mode);return}
 chrome.runtime.sendNativeMessage(host,"check",r=>send(chrome.runtime.lastError?"error":r));return true
});
