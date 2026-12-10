/* Ficha pessoal: atributos, Mana, XP e Essência persistentes. */
window.ParagonCharacterSheet=(()=>{
 const root=document.getElementById('characterStats'),keys=['cor','agi','ins','esp'],labels=['Corpo','Agilidade','Instinto','Espírito'];
 let context=null,saved=null,draft=null,busy=false,generation=0,notice='',failed=false;
 const rules=level=>Number.isInteger(level)&&level>=1&&level<=12?{budget:2*level+2,cap:2+Math.ceil((level-1)/2),hp:8+4*level,mana:6+2*level,xpNext:level<12?250*level:0}:null;
 const essenceReward=level=>level===1?10:5*level;
 const progressionReady=()=>Number.isInteger(saved?.xp)&&saved.xp>=0&&Number.isInteger(saved?.essence)&&saved.essence>=0;
 let xpInput='',essenceInput='';
 function amount(v){const n=Number(v);return /^\d+$/.test(String(v).trim())&&Number.isSafeInteger(n)&&n>=1&&n<=100000?n:null}
 const metrics=d=>{const r=rules(d.level);return r?{hp:r.hp+2*d.cor,mana:r.mana+2*d.esp,guard:8+d.agi,initiative:d.agi,remaining:r.budget-keys.reduce((n,k)=>n+d[k],0)}:null};
 function node(tag,cls,t){const a=document.createElement(tag);a.className=cls||'';if(t!==undefined)a.textContent=t;return a}
 function button(t,fn,disabled=false,cls=''){const b=node('button',cls,t);b.type='button';b.disabled=disabled;b.onclick=fn;return b}
 const dirty=()=>!!saved&&!!draft&&['level',...keys].some(k=>saved[k]!==draft[k]);
 function reset(){generation++;context=saved=draft=null;busy=false;notice='';failed=false;xpInput=essenceInput='';root.replaceChildren();root.hidden=true}
 function attach(parent){if(root.parentNode!==parent)parent.append(root)}
 function error(e){return e?.code==='PGRST202'||e?.code==='42883'?'Ative a ficha e a progressão no Supabase: ficha-personagem-supabase.sql e progressao-personagem-supabase.sql.':e?.message||String(e)}
 function accept(r){if(!r||!Number.isInteger(r.level)||keys.some(k=>!Number.isInteger(r[k])))throw Error('Ficha inválida.');saved={...r};draft={...r};context?.onLevel(r.level)}
 async function request(fn,args,replace=true){if(!context||busy)return;const gen=generation,c=context;busy=true;notice='';failed=false;render();try{const r=await window.EdenRooms.rpc(c.client,fn,{p_room:c.room,p_character:c.id,...args});if(gen!==generation)return;accept(r);if(fn==='eden_character_xp_add'){xpInput='';notice='XP adicionado.'}else if(fn==='eden_character_level_up'){notice='Nível '+r.level+' alcançado! +2 pontos de atributos e +'+essenceReward(r.level)+' Essências.'}else if(fn==='eden_character_essence_change'){essenceInput='';notice='Saldo de Essência atualizado.'}}catch(e){if(gen===generation){notice=error(e);failed=true}}finally{if(gen===generation){busy=false;render()}}}
 function connect(c){if(!c){if(context)reset();return}const key=c.room+'|'+c.id+'|'+c.owner;if(context?.key===key){context={...c,key};return}reset();context={...c,key};root.hidden=false;request('eden_character_sheet_read',{})}
 function reload(){if(dirty()&&!confirm('Descartar alterações de atributos não salvas?'))return;request('eden_character_sheet_read',{})}
 function change(k,d){if(busy||!draft)return;const r=rules(draft.level),m=metrics(draft);if(!r||draft[k]+d<0||draft[k]+d>r.cap||(d>0&&m.remaining<=0))return;draft[k]+=d;render()}
 function changeLevel(level){if(busy||!draft||progressionReady())return;const r=rules(level);if(!r)return;if(keys.some(k=>draft[k]>r.cap)||keys.reduce((n,k)=>n+draft[k],0)>r.budget){notice='Reduza os atributos antes de mudar de nível.';failed=true;render();return}draft.level=level;notice='';failed=false;render()}
 function save(){if(!dirty()||busy)return;request('eden_character_sheet_save',{p_revision:saved.revision,p_level:draft.level,...Object.fromEntries(keys.map(k=>['p_'+k,draft[k]]))})}
 function mana(d){if(dirty()||busy||!saved)return;request('eden_character_mana_change',{p_revision:saved.revision,p_delta:d})}
 function progressionPanel(){
 const panel=node('section','profile-progression'),r=rules(saved.level),ready=progressionReady(),locked=busy||dirty();
 const heading=node('div','profile-progression-heading');heading.append(node('h4','','Progressão'),node('strong','','Nível '+String(saved.level).padStart(2,'0')));panel.append(heading);
 if(!ready){panel.append(node('p','status','Execute progressao-personagem-supabase.sql para ativar XP, Essências e avanço automático.'));return panel}
 const maximum=r.xpNext,complete=maximum>0&&saved.xp>=maximum;
 const summary=node('div','profile-xp-summary');summary.append(node('span','','Experiência'),node('strong','',maximum?saved.xp+' / '+maximum+' XP':'Nível máximo · '+saved.xp+' XP restante'));panel.append(summary);
 const progress=node('progress','profile-xp-bar');progress.max=maximum||1;progress.value=maximum?Math.min(saved.xp,maximum):1;progress.setAttribute('aria-label','Experiência para o próximo nível');
 const line=node('div','profile-progression-line'),advance=button('Subir de nível',()=>{if(!progressionReady()||dirty()||busy||saved.level>=12||saved.xp<rules(saved.level).xpNext)return;request('eden_character_level_up',{p_revision:saved.revision})},locked||!complete,'pf-primary');line.append(progress,advance);panel.append(line);
 if(maximum)panel.append(node('small','profile-progression-hint',complete?'Próximo nível: +2 pontos de atributos e +'+essenceReward(saved.level+1)+' Essências.':'Faltam '+(maximum-saved.xp)+' XP · próximo nível: +2 pontos e +'+essenceReward(saved.level+1)+' Essências.'));
 function input(label,value,onInput){const el=node('input','profile-progression-input');el.type='number';el.min='1';el.max='100000';el.step='1';el.inputMode='numeric';el.placeholder=label;el.setAttribute('aria-label',label);el.value=value;el.disabled=locked;el.oninput=()=>onInput(el.value);return el}
 const xpRow=node('div','profile-progression-line'),xpAdd=button('Adicionar XP',()=>{const n=amount(xpInput);if(n&&saved.level<12)request('eden_character_xp_add',{p_revision:saved.revision,p_amount:n})},locked||!amount(xpInput)||!maximum);
 const xpField=input('Quantidade de XP',xpInput,v=>{xpInput=v;xpAdd.disabled=locked||!amount(v)||!maximum});xpField.disabled=locked||!maximum;xpRow.append(xpField,xpAdd);panel.append(xpRow);
 const balance=node('div','profile-xp-summary');balance.append(node('span','','Essências disponíveis'),node('strong','profile-essence',saved.essence+' ✦'));panel.append(balance);
 const essRow=node('div','profile-progression-line profile-essence-line'),add=button('+ Receber',()=>{const n=amount(essenceInput);if(n)request('eden_character_essence_change',{p_revision:saved.revision,p_delta:n})},locked||!amount(essenceInput)),spend=button('− Gastar',()=>{const n=amount(essenceInput);if(n&&n<=saved.essence)request('eden_character_essence_change',{p_revision:saved.revision,p_delta:-n})},locked||!amount(essenceInput)||amount(essenceInput)>saved.essence);
 const ef=input('Quantidade de Essências',essenceInput,v=>{essenceInput=v;add.disabled=locked||!amount(v);spend.disabled=locked||!amount(v)||amount(v)>saved.essence});essRow.append(ef,add,spend);panel.append(essRow,node('small','profile-progression-hint','Registre recompensas e gastos de magias, equipamentos e melhorias. Não há débito automático nas compras.'));
 if(locked&&dirty())panel.append(node('small','profile-progression-hint','Salve os atributos antes de alterar a progressão.'));return panel
 }
 function render(){root.replaceChildren();root.hidden=!context;if(!context)return;const title=node('div','profile-heading');title.append(node('h3','','Atributos'));if(draft&&rules(draft.level)&&!progressionReady()){const sel=node('select','profile-level');sel.setAttribute('aria-label','Nível do personagem');for(const lv of [1,2]){const o=node('option','','Nível 0'+lv);o.value=String(lv);sel.append(o)}sel.value=String(draft.level);sel.disabled=busy;sel.onchange=()=>changeLevel(Number(sel.value));title.append(sel)}root.append(title);
 if(!draft){root.append(node('p',failed?'pf-error':'status',notice||'Carregando ficha…'));if(!busy)root.append(button('Sincronizar',reload));return}
 const m=metrics(draft);if(!m){root.append(node('p','status','Progressão deste nível ainda não configurada.'));return}
 root.append(progressionPanel(),node('p','profile-remaining',m.remaining+' pontos restantes'));
 for(let i=0;i<keys.length;i++){const k=keys[i],row=node('div','profile-attribute'),name=node('div');name.append(node('strong','',k.toUpperCase()),node('small','',labels[i]));const minus=button('−',()=>change(k,-1),busy||draft[k]<=0),plus=button('+',()=>change(k,1),busy||m.remaining<=0||draft[k]>=rules(draft.level).cap);minus.setAttribute('aria-label','Diminuir '+labels[i]);plus.setAttribute('aria-label','Aumentar '+labels[i]);row.append(name,minus,node('strong','profile-value','+'+draft[k]),plus);root.append(row)}
 const grid=node('div','profile-metrics');
 function metric(label,value,formula,cls){const a=node('div','profile-metric '+(cls||''));a.append(node('small','',label),node('strong','',value),node('small','profile-formula',formula));grid.append(a);return a}
 const life=metric('Vida máxima',m.hp+' PV',rules(draft.level).hp+' + (COR × 2)','profile-hp');
 const allocated=context.gridTotal();if(allocated!==null){life.append(node('small','profile-allocation',allocated+' / '+m.hp+' PV na grid'));if(allocated!==m.hp){life.append(button('Ajustar grid',()=>context.applyGrid(m.hp),busy||dirty()||context.gridLocked(),'profile-grid-apply'))}}
 const current=dirty()?Math.max(0,m.mana-Math.max(0,metrics(saved).mana-saved.mana)):saved.mana;
 const mp=metric('Mana máxima',m.mana+' PM',rules(draft.level).mana+' + (ESP × 2)','profile-mana');const bar=node('div','profile-mana-controls'),minus=button('−',()=>mana(-1),busy||dirty()||current<=0),plus=button('+',()=>mana(1),busy||dirty()||current>=m.mana);minus.setAttribute('aria-label','Gastar 1 Mana');plus.setAttribute('aria-label','Recuperar 1 Mana');bar.append(minus,node('strong','',current+' / '+m.mana),plus);mp.append(bar);
 metric('Guarda',String(m.guard),'8 + AGI');metric('Iniciativa','2d6 + '+m.initiative,'2d6 + AGI');root.append(grid);
 const controls=node('div','profile-actions');controls.append(button('Salvar atributos',save,busy||!dirty(),'pf-primary'),button('Restaurar',()=>{draft={...saved};notice='';failed=false;render()},busy||!dirty()));root.append(controls);if(notice||busy)root.append(node('p',failed?'pf-error':'status',notice||'Sincronizando…'))}
 return {connect,reset,attach,reload,render,dirty,busy:()=>busy,rules,metrics};
})();
