const box=document.querySelector('#auto'),state=document.querySelector('#state');
const labels={ready:"VozLocal 8 conectada",recording:"Grabando · Detené desde la barra",paused:"Detenida para esta llamada",manual:"Grabación manual en curso",busy:"Procesando otra reunión. Todavía no graba.",closed:"Abrí VozLocal 8 en Windows",audio:"Revisá los dispositivos en VozLocal",error:"No se pudo conectar con VozLocal 8",other:"Hay otra sesión automática en curso",idle:"Esperando la llamada"};
chrome.storage.local.get("enabled").then(v=>box.checked=!!v.enabled);
box.onchange=()=>chrome.storage.local.set({enabled:box.checked});
async function refresh(){state.textContent=labels[await chrome.runtime.sendMessage('status')]||labels.error}
refresh();setInterval(refresh,3000);
