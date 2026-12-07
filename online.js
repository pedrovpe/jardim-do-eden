/* Sem bibliotecas externas. Apenas a chave publishable/anon é permitida. */
window.EdenOnline=(()=>{
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 function config(url,key){url=String(url).trim().replace(/\/$/,'');key=String(key).trim();if(!/^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(url))throw Error('Use a URL HTTPS do projeto Supabase (.supabase.co).');let legacy=false; if(!/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)){try{const part=key.split('.')[1];const data=JSON.parse(atob(part.replace(/-/g,'+').replace(/_/g,'/').padEnd(Math.ceil(part.length/4)*4,'=')));legacy=data.role==='anon'}catch{}if(!legacy)throw Error('Use somente a chave publishable ou anon, nunca service_role ou secret.')}return {url,key,legacy}}
 async function rpc(c,fn,args={}){const headers={'Content-Type':'application/json',apikey:c.key};if(c.legacy)headers.Authorization='Bearer '+c.key;const r=await fetch(c.url+'/rest/v1/rpc/'+fn,{method:'POST',headers,body:JSON.stringify(args),cache:'no-store'});if(!r.ok){const t=await r.json().catch(()=>({}));throw Error(t.message||'Falha na conexão ('+r.status+').')}return r.json()}
 function safePortrait(s){return typeof s==='string'&&/^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$/.test(s)&&s.length<=80000?s:''}
 return {config,rpc,uuid,safePortrait};
})();
