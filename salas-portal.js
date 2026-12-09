/* Entrada em salas — registro de universos e navegação compartilhada. */
window.EdenRooms=(()=>{
 const worlds=Object.freeze({'jardim-do-eden':{name:'Jardim do Éden',master:'mestre.html',player:'jogador.html',library:[{name:'Arsenal',description:'Armas, escudos, roupas e filtros de equipamentos.',path:'arsenal.html',icon:'arsenal'},{name:'Árvore de habilidades',description:'Árvore Elemental, magias e calculadora de melhorias.',path:'arvore.html',icon:'skills'}],bestiary:{base:'universos/jardim-do-eden/bestiario/',parts:5,count:115,version:1}}});
 const key=(u,p,role)=>'eden-room-selection-v1:'+p.url+':'+u.id+':'+role;
 function remember(u,p,role,id){try{sessionStorage.setItem(key(u,p,role),id)}catch{}}
 function selected(u,p,role){try{return sessionStorage.getItem(key(u,p,role))||''}catch{return ''}}
 function forget(u,p,role){try{sessionStorage.removeItem(key(u,p,role))}catch{}}
 async function rpc(client,fn,args={}){const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),15000);try{const r=await client.rpc(fn,args).abortSignal(controller.signal);if(r.error)throw r.error;if(r.data?.error)throw Error(r.data.error);return r.data}finally{clearTimeout(timer)}}
 function message(e){return e?.code==='PGRST202'||e?.code==='42883'?'O administrador precisa executar salas-portal-supabase.sql no Supabase.':e?.message||String(e)}
 function valid(r){return !!r&&window.EdenOnline.uuid.test(r.room||'')&&!!worlds[r.world]}
 const catalogs=new Map();
 async function bestiary(world){const spec=worlds[world]?.bestiary;if(!spec)throw Error('Bestiário indisponível para este universo.');if(!catalogs.has(world)){const promise=(async()=>{const parts=await Promise.all(Array.from({length:spec.parts},async(_,i)=>{const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),20000);try{const response=await fetch('./'+spec.base+'parte-'+(i+1)+'.json?v='+spec.version,{signal:controller.signal});if(!response.ok)throw Error('Não foi possível carregar o bestiário oficial (parte '+(i+1)+').');const a=await response.json();if(!Array.isArray(a))throw Error('Bestiário inválido.');return a}finally{clearTimeout(timer)}}));const all=parts.flat();if(all.length!==spec.count||new Set(all.map(a=>a.id)).size!==spec.count||all.some(a=>!a.id||!a.name||!Array.isArray(a.cells)||a.cells.length!==81||a.cells.some(c=>!Number.isSafeInteger(c.pv)||c.pv<0||c.pv>999999)||a.hp!==a.cells.reduce((s,c)=>s+c.pv,0)||!window.EdenOnline.safePortrait(a.portrait)))throw Error('O bestiário oficial está incompleto ou inválido.');return all})();catalogs.set(world,promise);promise.catch(()=>{if(catalogs.get(world)===promise)catalogs.delete(world)})}return catalogs.get(world)}
 return {worlds,remember,selected,forget,rpc,message,valid,bestiary};
})();
