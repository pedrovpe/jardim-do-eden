/* Entrada em salas — registro de universos e navegação compartilhada. */
window.EdenRooms=(()=>{
 const worlds=Object.freeze({'jardim-do-eden':{name:'Jardim do Éden',master:'mestre.html',player:'jogador.html'}});
 const key=(u,p,role)=>'eden-room-selection-v1:'+p.url+':'+u.id+':'+role;
 function remember(u,p,role,id){try{sessionStorage.setItem(key(u,p,role),id)}catch{}}
 function selected(u,p,role){try{return sessionStorage.getItem(key(u,p,role))||''}catch{return ''}}
 function forget(u,p,role){try{sessionStorage.removeItem(key(u,p,role))}catch{}}
 async function rpc(client,fn,args={}){const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),15000);try{const r=await client.rpc(fn,args).abortSignal(controller.signal);if(r.error)throw r.error;if(r.data?.error)throw Error(r.data.error);return r.data}finally{clearTimeout(timer)}}
 function message(e){return e?.code==='PGRST202'||e?.code==='42883'?'O administrador precisa executar salas-portal-supabase.sql no Supabase.':e?.message||String(e)}
 function valid(r){return !!r&&window.EdenOnline.uuid.test(r.room||'')&&!!worlds[r.world]}
 return {worlds,remember,selected,forget,rpc,message,valid};
})();
