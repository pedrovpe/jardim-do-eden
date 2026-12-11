/* Segunda árvore de progressão: consulta de técnicas físicas. Não altera fichas nem saldos. */
(()=>{
 const $=id=>document.getElementById(id),tabs=$('treeTypeTabs'),elemental=$('elementalTreePanel'),martial=$('martialTreePanel'),buttons=$('martialBases'),cards=$('martialCards'),search=$('martialSearch'),tier=$('martialTier'),all=window.PARAGON_MARTIAL;
 const node=(tag,cls,text)=>{const a=document.createElement(tag);a.className=cls||'';if(text!==undefined)a.textContent=text;return a};
 let selected=all[0].id;
 const normalize=v=>String(v).normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
 function show(kind){const isMartial=kind==='martial';elemental.hidden=isMartial;martial.hidden=!isMartial;$('openCalc').hidden=isMartial;for(const b of tabs.querySelectorAll('button'))b.setAttribute('aria-pressed',String(b.dataset.tree===kind));if(!isMartial)requestAnimationFrame(()=>window.dispatchEvent(new Event('resize')))}
 for(const b of tabs.querySelectorAll('button'))b.onclick=()=>show(b.dataset.tree);
 function choose(id){selected=id;search.value='';tier.value='';render()}
 function render(){
  const q=normalize(search.value.trim()),level=tier.value;
  for(const b of buttons.querySelectorAll('button'))b.setAttribute('aria-pressed',String(b.dataset.base===selected));
  const base=all.find(x=>x.id===selected);$('martialTitle').textContent=base.name;$('martialIntro').textContent=base.description;cards.style.setProperty('--branch',base.color);
  cards.replaceChildren();
  let shown=0;
  for(const rarity of ['Fraca','Média','Forte']){
   if(level&&level!==rarity)continue;
   const rows=base.skills.filter(s=>s.tier===rarity&&(!q||normalize(s.name+' '+s.effect+' '+s.type).includes(q)));if(!rows.length)continue;
   shown+=rows.length;
   const group=node('section','martial-tier'),title=node('h3','martial-tier-title',({Fraca:'Fracas',Média:'Médias',Forte:'Fortes'})[rarity]+' · '+rows.length),list=node('div','martial-card-grid');group.append(title,list);
   for(const s of rows){const a=node('article','martial-card');a.dataset.tier=s.tier;
    const top=node('div','martial-card-meta');top.append(node('span','martial-rarity',s.tier+' · '+s.type),node('strong','martial-price',s.points+' Ess.'));
    a.append(top,node('h4','',s.name),node('p','martial-effect',s.effect));
    const foot=node('div','martial-card-foot');foot.append(node('span','','Uso: '+s.limit),node('span','','Mana: 0'));a.append(foot);list.append(a)
   }cards.append(group)
  }
  $('martialCount').textContent=shown+' de 10 técnicas';if(!shown)cards.append(node('p','martial-empty','Nenhuma técnica corresponde à busca neste fundamento.'));
 }
 // A árvore e seus atalhos são botões reais; o mapa tem as mesmas cinco bases.
 for(const b of all){const x=node('button','martial-base');x.type='button';x.dataset.base=b.id;x.style.setProperty('--branch',b.color);x.append(node('span','martial-base-icon',b.symbol),node('strong','',b.name),node('small','','10 técnicas'));x.onclick=()=>choose(b.id);buttons.append(x)}
 search.addEventListener('input',render);tier.addEventListener('change',render);render();
 show(new URLSearchParams(location.search).get('arvore')==='marcial'?'martial':'elemental');
})();
