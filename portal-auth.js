/* Portal compartilhado: a função escolhida é navegação, não permissão. */
window.EdenPortal=(()=>{
 const CONFIG='eden-player-project-v1',ROLE='eden-portal-role-v1';
 // Public browser credentials only. Supabase Auth and RLS protect account data.
 const PUBLIC_PROJECT=Object.freeze({"url":"https://vrpkzkmnnzztuqgtdbyc.supabase.co","key":"sb_publishable_lhCVmaA4DFnN-gVTT2wRNQ_tOu4pIL9"});
 const read=k=>{try{return JSON.parse(localStorage.getItem(k)||'null')}catch{return null}};
 const write=(k,v)=>{try{localStorage.setItem(k,JSON.stringify(v))}catch{}};
 function config(){const p=new URLSearchParams(location.hash.slice(1)),E=window.EdenOnline;if(p.has('url')||p.has('key'))return E.config(p.get('url'),p.get('key'));for(const c of [read(CONFIG),read('eden-player-room-v1'),read('eden-cloud-room-v4')?.cloud,PUBLIC_PROJECT]){if(!c)continue;try{return E.config(c.url,c.key)}catch{}}return null}
 let loading=null;
 function sdk(){if(window.supabase?.createClient)return Promise.resolve(window.supabase);if(!loading)loading=new Promise((resolve,reject)=>{const s=document.createElement('script');s.src='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.120.0';s.crossOrigin='anonymous';s.onload=()=>window.supabase?.createClient?resolve(window.supabase):reject(Error('Biblioteca de login indisponível.'));s.onerror=()=>reject(Error('Não foi possível carregar o login. Verifique a conexão.'));document.head.append(s)}).catch(e=>{loading=null;throw e});return loading}
 async function connect(p){const lib=await sdk();write(CONFIG,p);return lib.createClient(p.url,p.key,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:false,storageKey:'eden-player-auth-'+new URL(p.url).hostname}})}
 function rememberRole(user,role,p){if(!user?.id||!p||!['mestre','jogador'].includes(role))return;const map=read(ROLE)||{};map[p.url+'|'+user.id]=role;write(ROLE,map)}
 function lastRole(user,p){return read(ROLE)?.[p?.url+'|'+user?.id]==='mestre'?'mestre':'jogador'}
 function loginUrl(role){const u=new URL('jogador.html',location.href);u.searchParams.set('modo',role);const p=new URLSearchParams(location.hash.slice(1));if(p.has('url')&&p.has('key')){if(role==='mestre')p.delete('sala');u.hash=p.toString()}return u.href}
 function go(role){location.replace(new URL(role==='mestre'?'mestre.html':'jogador.html',location.href).href)}
 return {config,sdk,connect,rememberRole,lastRole,loginUrl,go};
})();
