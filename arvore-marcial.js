/* Árvore Marcial: instância independente do mapa interativo da Elemental. */
(()=>{
'use strict';
const all=window.PARAGON_MARTIAL,PRIMARIES=all.map(b=>({...b,branches:[]})),ACTIVE_SKILLS=Object.fromEntries(all.map(b=>[b.id,b.skills]));
const CIDADELA=true,PAIRS=[],SUPREMES=[],BRANCH_ESSENCE=50,COMBO_ESSENCE=50,SUPREME_ESSENCE=75;
const $=id=>document.getElementById('martial-'+id),ns='http://www.w3.org/2000/svg',svg=$('tree'),world=$('world'),detail=$('details');
let tierFilter='';
const nodes=new Map(), primaryPos=new Map(), expanded=new Set();
let selected=null,skillIndex=null,query='',camera={x:0,y:0,s:1},W=800,H=600,fitScale=1,visible=[],pointers=new Map(),gesture=null;
const E=(tag,attrs={},text)=>{const n=document.createElementNS(ns,tag);for(const[k,v]of Object.entries(attrs))n.setAttribute(k,v);if(text!==undefined)n.textContent=text;return n};
const HEl=(tag,cls='',text)=>{const n=document.createElement(tag);if(cls)n.className=cls;if(text!==undefined)n.textContent=text;return n};
const button=(label,fn,cls='')=>{const b=HEl('button',cls,label);b.type='button';b.onclick=fn;return b};
const polar=(r,a)=>({x:r*Math.cos(a),y:r*Math.sin(a)});
const CARD=80,CARD_DESIGN=264,STEP=122,ROW=122,FIRST=385,BRANCH=805,ADVANCED=1430,SUPREME=2030,FINAL=2280;
function radial(p,r,t=0){return {x:r*Math.cos(p.angle)-t*Math.sin(p.angle),y:r*Math.sin(p.angle)+t*Math.cos(p.angle)}}
function addElement(n){Object.assign(n,polar(n.radius,n.angle));nodes.set(n.id,n);return n}
PRIMARIES.forEach((p,i)=>{p.kind='Fundamento';p.stage=1;p.radius=212;p.first=FIRST;p.angle=-Math.PI/2+i*Math.PI*2/5;p.parents=[];addElement(p);primaryPos.set(p.id,p);});
if(!CIDADELA)PAIRS.forEach(([a,b,id,name,color])=>addElement({id,name,kind:'Combinação',stage:2,parents:[a,b],color,angle:nodes.get(a).angle+Math.PI/5,radius:BRANCH,first:ADVANCED}));
if(!CIDADELA)SUPREMES.forEach(([a,b,c,id,name,color])=>addElement({id,name,kind:'Supremo',stage:3,parents:[a,b,c],color,angle:nodes.get(b).angle,radius:SUPREME,first:FINAL}));
const ELEMENTS=[...nodes.values()];
function requirement(n){if(n.stage===1)return 'Disponível desde o início';const cost=n.kind==='Ramificação'?BRANCH_ESSENCE:n.kind==='Combinação'?COMBO_ESSENCE:SUPREME_ESSENCE;return cost+' Essências investidas em cada: '+n.parents.map(id=>nodes.get(id).name).join(', ')}
function descendants(n){return ELEMENTS.filter(x=>x.parents.includes(n.id))}
function skillRows(id){return [[0,1,2,3],[4,5,6],[7,8,9]]}
for(const n of ELEMENTS){const list=skillsFor(n.id);skillRows(n.id).forEach((indices,row)=>indices.forEach((i,col)=>{const skill=list[i],id=n.id+'-skill-'+i;nodes.set(id,{id,name:skill.name,kind:'Habilidade',parent:n.id,color:n.color,index:i,skill,...radial(n,n.first+ROW*row,(col-(indices.length-1)/2)*STEP)})}))}
function makeVisible(){visible=[];for(const n of ELEMENTS){if(n.stage===1||expanded.has(n.id)||n.parents.some(id=>expanded.has(id))){visible.push(n);if(expanded.has(n.id))for(let i=0;i<skillsFor(n.id).length;i++)visible.push(nodes.get(n.id+'-skill-'+i))}}}
function openAncestors(n){for(const id of n.parents){const p=nodes.get(id);openAncestors(p);expanded.add(id)}}
function prune(){let changed=true;while(changed){changed=false;for(const n of ELEMENTS)if(n.stage>1&&expanded.has(n.id)&&!n.parents.some(id=>expanded.has(id))){expanded.delete(n.id);changed=true}}}
function line(a,b,color,opacity=.5,dashed=false){world.append(E('line',{x1:a.x,y1:a.y,x2:b.x,y2:b.y,stroke:color,'stroke-width':1.7,'stroke-opacity':opacity,...(dashed?{'stroke-dasharray':'5 5'}:{})}))}
function drawCard(n){const a=n.skill,g=E('g',{class:'node card-node',transform:'translate('+n.x+' '+n.y+')','data-node':n.id,tabindex:'0',role:'button','aria-label':a.name+' — '+a.tier+', '+a.points+' Essências, '+a.limit});const active=selected===n.parent&&skillIndex===n.index;g.append(E('rect',{class:'halo',x:-CARD/2-5,y:-CARD/2-5,width:CARD+10,height:CARD+10,rx:12,fill:'none',stroke:n.color,'stroke-width':3,opacity:active?1:.25}));const fo=E('foreignObject',{x:-CARD_DESIGN/2,y:-CARD_DESIGN/2,width:CARD_DESIGN,height:CARD_DESIGN,transform:'scale('+(CARD/CARD_DESIGN)+')','pointer-events':'none'});const card=HEl('div','magic-card');card.style.setProperty('--ec',n.color);const top=HEl('div','mc-top');top.append(HEl('span','mc-tier',a.tier+' · '+a.type),HEl('span','','MARCIAL'));card.append(top,HEl('div','mc-name',a.name));const meta=HEl('div','mc-meta');for(const [l,v]of [['Essência',a.points],['Mana',0],['Uso',a.limit==='Permanente'?'Passiva':a.limit.split(' ')[0]+'/combate']]){const d=HEl('div');d.append(HEl('small','',l),HEl('strong','',String(v)));meta.append(d)}card.append(meta,HEl('div','mc-line','Ativação: '+a.type),HEl('div','mc-line','Limite: '+a.limit));const fx=HEl('div','mc-effect'),p=HEl('p');const prose=HEl('div','mc-prose');if(a.description)prose.append(HEl('p','mc-description',a.description));p.append(HEl('b','','Efeito: '),document.createTextNode(a.effect));prose.append(p);fx.append(prose);if(a.grid){const mini=HEl('div','mc-grid');for(const v of a.grid)mini.append(HEl('span',v?'hit':'',v?String(v):''));fx.append(mini)}card.append(fx,HEl('div','mc-foot','Requisito: compra livre'));fo.append(card);g.append(fo);g.append(E('rect',{x:-CARD/2,y:-CARD/2,width:CARD,height:CARD,rx:8,fill:'transparent','pointer-events':'all'}));g.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();choose(n.id,true)}});return g}
function renderTree(){makeVisible();world.replaceChildren();const maxR=expanded.size?1100:550;for(let r=38;r<=maxR;r+=80)world.append(E('circle',{r,fill:'none',stroke:'#d6af61','stroke-opacity':.055}));
const center={x:0,y:0}, shown=new Set(visible.map(n=>n.id));
world.append(E('path',{d:PRIMARIES.map((p,i)=>(i?'L':'M')+p.x+' '+p.y).join(' ')+' Z',fill:'none',stroke:'#d6af61','stroke-opacity':.32,'stroke-dasharray':'5 5'}));
for(const p of PRIMARIES)line(center,p,p.color,.55);
for(const n of ELEMENTS)if(expanded.has(n.id)){const rows=skillRows(n.id),end=radial(n,n.first+(rows.length-1)*ROW+65);line(n,end,n.color,.46);for(let row=0;row<rows.length;row++){const count=rows[row].length,r=n.first+ROW*row,t=(count-1)*STEP/2;line(radial(n,r,-t),radial(n,r,t),n.color,.63)}}
for(const n of ELEMENTS)if(shown.has(n.id)&&n.stage>1){for(const id of n.parents){const p=nodes.get(id);if(!shown.has(id))continue;const start=expanded.has(id)?radial(p,p.first+2*ROW+65):p;
if(n.kind==='Combinação'){const a=radial(n,260),b=radial(n,BRANCH-45);line(p,a,n.color,.55,true);line(a,b,n.color,.65,true);line(b,n,n.color,.65,true)}
else {line(start,n,n.color,.65,n.kind==='Supremo')}}}
world.append(E('circle',{r:44,fill:'#183859',stroke:'#d6af61','stroke-width':1.5}),E('circle',{r:36,fill:'none',stroke:'#d6af61','stroke-opacity':.35}),E('path',{d:'M0 -29 L7 -8 L29 0 L7 8 L0 29 L-7 8 L-29 0 L-7 -8Z',fill:'#d6af61'}),E('circle',{r:7,fill:'#f2dfac'}));
for(const n of visible){if(n.kind==='Habilidade'){world.append(drawCard(n));continue}
 const g=E('g',{class:'node',transform:'translate('+n.x+' '+n.y+')','data-node':n.id,tabindex:'0',role:'button','aria-label':n.name+' — '+n.kind+' — '+requirement(n),'aria-expanded':String(expanded.has(n.id))});const sel=selected===n.id,prim=n.stage===1;
 if(prim){g.append(E('circle',{class:'halo',r:45,fill:'none',stroke:n.color,'stroke-opacity':.45,opacity:sel?1:.15,'stroke-width':3}),E('circle',{r:39,fill:'#193654',stroke:n.color,'stroke-width':sel?3:1.5}),E('circle',{r:32,fill:n.color,'fill-opacity':.10,stroke:n.color,'stroke-opacity':.3}),E('text',{y:-5,'text-anchor':'middle','font-size':21,fill:n.color},n.symbol),E('text',{y:15,'text-anchor':'middle','font-size':14,'font-weight':'bold',fill:n.color},n.name),E('circle',{cx:30,cy:29,r:10,fill:'#0e2039',stroke:n.color}),E('text',{x:30,y:33,'font-size':12,'text-anchor':'middle',fill:n.color},expanded.has(n.id)?'−':'+'))}
 else {const w=n.kind==='Ramificação'?112:140;const sub=n.kind==='Supremo'?SUPREME_ESSENCE+' Ess. em cada um dos 3':n.kind==='Combinação'?COMBO_ESSENCE+' Ess. em cada primordial':BRANCH_ESSENCE+' Ess. em '+nodes.get(n.parents[0]).name;
 g.append(E('rect',{class:'halo',x:-w/2-4,y:-24,width:w+8,height:48,rx:9,fill:'none',stroke:n.color,'stroke-opacity':.5,opacity:sel?1:.12}),E('rect',{x:-w/2,y:-20,width:w,height:40,rx:7,fill:'#18304f',stroke:n.color,'stroke-width':sel?2.5:1.2,...(n.kind==='Combinação'?{'stroke-dasharray':'4 3'}:{})}),E('text',{'text-anchor':'middle',y:-2,'font-size':12,'font-weight':'bold',fill:n.color},n.name+' '+(expanded.has(n.id)?'−':'+')),E('text',{'text-anchor':'middle',y:12,'font-size':8,fill:'#bbcce2'},sub))}
 g.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();choose(n.id,true)}});world.append(g)}
applyCamera();renderQuick()}
function renderQuick(){const q=$('quick');q.replaceChildren();for(const p of PRIMARIES){const b=button(p.name,()=>choose(p.id,true));b.style.setProperty('--c',p.color);b.setAttribute('aria-pressed',String(expanded.has(p.id)));q.append(b)}}
function choose(id,toggle=false){const n=nodes.get(id);if(!n)return;query='';tierFilter='';if(n.kind==='Habilidade'){const p=nodes.get(n.parent);openAncestors(p);expanded.add(p.id);selected=p.id;skillIndex=n.index;renderTree();renderDetails();camera.s=Math.max(camera.s,3.3);center(n);return}
 selected=id;skillIndex=null;const close=toggle&&expanded.has(id);if(close){expanded.delete(id);prune();selected=null}else{openAncestors(n);expanded.add(id)}renderTree();renderDetails();if(close||expanded.size>1&&n.stage===1)fit();else fitSector(id)}
function openEveryElement(){for(const n of ELEMENTS)expanded.add(n.id);selected=null;skillIndex=null;renderTree();renderDetails();fit()}
function fitSector(id){const group=visible.filter(n=>n.id===id||n.parent===id);fit(group)}
function onScreen(n){const x=camera.x+n.x*camera.s,y=camera.y+n.y*camera.s;return x>55&&x<W-55&&y>45&&y<H-45}
function center(n){camera.x=W/2-n.x*camera.s;camera.y=H/2-n.y*camera.s;applyCamera()}
// Limites de zoom independentes do último elemento centralizado.
function treeBounds(arr,includeCenter=false){let x0=Infinity,y0=Infinity,x1=-Infinity,y1=-Infinity;for(const n of arr){const w=n.kind==='Habilidade'?CARD/2+10:n.stage===1?49:n.kind==='Ramificação'?62:78,h=n.kind==='Habilidade'?CARD/2+10:n.stage===1?49:48;x0=Math.min(x0,n.x-w);x1=Math.max(x1,n.x+w);y0=Math.min(y0,n.y-h);y1=Math.max(y1,n.y+h)}if(includeCenter||!arr.length){x0=Math.min(x0,-65);y0=Math.min(y0,-65);x1=Math.max(x1,65);y1=Math.max(y1,65)}return{x0,y0,x1,y1}}
function boundsScale(b,pad=24){return Math.max(.00001,Math.min(Math.max(1,W-2*pad)/(b.x1-b.x0),Math.max(1,H-2*pad)/(b.y1-b.y0)))}
function overviewScale(){return boundsScale(treeBounds([...nodes.values()],true))}
function minZoom(){return overviewScale()*.2}
function applyCamera(){world.setAttribute('transform','translate('+camera.x+' '+camera.y+') scale('+camera.s+')');$('zoom').textContent=(camera.s*100).toFixed(camera.s<.1?1:0)+'%'}
function fit(group){makeVisible();const local=Array.isArray(group)&&group.length>0,b=treeBounds(local?group:visible,!local);fitScale=Math.min(boundsScale(b),1.45);camera.s=fitScale;camera.x=W/2-(b.x0+b.x1)/2*camera.s;camera.y=H/2-(b.y0+b.y1)/2*camera.s;applyCamera()}
function zoomAt(x,y,f){if(!Number.isFinite(f)||f<=0)return;const old=camera.s;camera.s=Math.max(minZoom(),Math.min(12,old*f));camera.x=x-(x-camera.x)*camera.s/old;camera.y=y-(y-camera.y)*camera.s/old;
// When all visible nodes fit, keep them inside the viewport even after zooming out from a remote card.
if(f<1){const b=treeBounds(visible,true);if(camera.s<=boundsScale(b)){const pad=16;camera.x=Math.max(pad-b.x0*camera.s,Math.min(W-pad-b.x1*camera.s,camera.x));camera.y=Math.max(pad-b.y0*camera.s,Math.min(H-pad-b.y1*camera.s,camera.y))}}
applyCamera()}
function xy(e){const r=svg.getBoundingClientRect();return {x:e.clientX-r.left,y:e.clientY-r.top}}
svg.addEventListener('wheel',e=>{e.preventDefault();const p=xy(e);zoomAt(p.x,p.y,Math.exp(-Math.max(-150,Math.min(150,e.deltaY))*.0025))},{passive:false});
svg.addEventListener('pointerdown',e=>{if(e.button!==0&&e.button!==1)return;e.preventDefault();const p=xy(e);pointers.set(e.pointerId,p);svg.setPointerCapture(e.pointerId);if(pointers.size===1)gesture={start:p,last:p,moved:false,node:e.target.closest('[data-node]')?.dataset.node};else if(pointers.size===2){const[a,b]=[...pointers.values()];gesture={moved:true,pinch:true,dist:Math.hypot(a.x-b.x,a.y-b.y),mid:{x:(a.x+b.x)/2,y:(a.y+b.y)/2}}}});
svg.addEventListener('pointermove',e=>{if(!pointers.has(e.pointerId)||!gesture)return;const p=xy(e);pointers.set(e.pointerId,p);if(pointers.size>=2){const[a,b]=[...pointers.values()],d=Math.hypot(a.x-b.x,a.y-b.y),m={x:(a.x+b.x)/2,y:(a.y+b.y)/2};if(gesture.pinch&&gesture.dist>0){camera.x+=m.x-gesture.mid.x;camera.y+=m.y-gesture.mid.y;zoomAt(m.x,m.y,d/gesture.dist)}gesture={moved:true,pinch:true,dist:d,mid:m}}else if(!gesture.pinch){if(Math.hypot(p.x-gesture.start.x,p.y-gesture.start.y)>5)gesture.moved=true;if(gesture.moved){camera.x+=p.x-gesture.last.x;camera.y+=p.y-gesture.last.y;svg.classList.add('dragging');applyCamera()}gesture.last=p}});
function end(e,cancel=false){if(!pointers.has(e.pointerId))return;const g=gesture;pointers.delete(e.pointerId);if(pointers.size===1){const p=[...pointers.values()][0];gesture={start:p,last:p,moved:true,node:null};return}if(!pointers.size){gesture=null;svg.classList.remove('dragging');if(!cancel&&g&&!g.moved&&g.node)choose(g.node,true)}}
svg.addEventListener('pointerup',e=>end(e));svg.addEventListener('pointercancel',e=>end(e,true));svg.addEventListener('lostpointercapture',e=>end(e,true));
$('minus').onclick=()=>zoomAt(W/2,H/2,1/1.25);$('plus').onclick=()=>zoomAt(W/2,H/2,1.25);$('fit').onclick=()=>fit();$('home').onclick=()=>{expanded.clear();selected=null;skillIndex=null;renderTree();renderDetails();fit()};
function skillsFor(id){return ACTIVE_SKILLS[id]||[]}
function normalize(v){return String(v??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase()}
function renderDetails(){
 detail.replaceChildren();
 if(!selected){detail.append(HEl('div','eyebrow','Guia de progressão'),HEl('h2','','5 fundamentos · 50 técnicas'),HEl('p','sub','Selecione um fundamento para expandir seus galhos. Compra livre com Essências, sem gasto de Mana. 4 fracas, 3 médias e 3 fortes em cada fundamento.'));return}
 const n=nodes.get(selected),h=HEl('h2','',n.name),list=skillsFor(n.id);h.style.color=n.color;
 detail.append(HEl('div','eyebrow','Fundamento marcial'),h,HEl('p','sub',n.description),HEl('p','provisional','Compra livre · Domínio completo: '+list.reduce((sum,s)=>sum+s.points,0)+' Essências.'),HEl('h3','','Habilidades'),HEl('p','sub',list.length+'/10 técnicas cadastradas · playtest'));
 const search=HEl('input','search');search.type='search';search.placeholder='Buscar técnica neste fundamento';search.setAttribute('aria-label','Buscar técnica');search.value=query;detail.append(search);
 const filter=HEl('select','search');filter.setAttribute('aria-label','Filtrar potência');for(const t of ['','Fraca','Média','Forte']){const o=HEl('option','',t||'Todas as potências');o.value=t;filter.append(o)}filter.value=tierFilter;detail.append(filter);
 const rows=HEl('div','skillList'),info=HEl('div');detail.append(info,rows);
 function showRows(){rows.replaceChildren();for(const t of ['Fraca','Média','Forte']){if(tierFilter&&tierFilter!==t)continue;const matches=list.map((s,i)=>({...s,i})).filter(s=>s.tier===t&&normalize(s.name+' '+s.effect+' '+s.type).includes(normalize(query)));if(!matches.length)continue;rows.append(HEl('div','tier',t+'s'));for(const s of matches){const b=button('',()=>{skillIndex=s.i;showRows();showSkill();renderTree();const card=nodes.get(selected+'-skill-'+s.i);if(card&&expanded.has(selected)){camera.s=Math.max(camera.s,3.3);center(card)}},'skill');b.append(HEl('span','','◆'),HEl('span','',s.name),HEl('small','',s.points+' Ess.'));b.setAttribute('aria-pressed',String(skillIndex===s.i));rows.append(b)}}if(!rows.children.length)rows.append(HEl('p','sub','Nenhuma técnica encontrada.'))}
 function showSkill(){info.replaceChildren();if(skillIndex===null)return;const s=list[skillIndex],wrap=HEl('div','rule');wrap.append(HEl('div','eyebrow',n.name+' · '+s.tier),HEl('h3','',s.name),HEl('p','provisional','Provisória · playtest'));const stats=HEl('div','stats');for(const [label,v] of [['Custo em Essência',s.points],['Mana',0],['Ativação',s.type],['Limite de uso',s.limit]]){const box=HEl('div','stat');box.append(HEl('small','',label),HEl('strong','',String(v)));stats.append(box)}wrap.append(stats,HEl('p','','Requisito: compra livre'),HEl('div','eyebrow','Efeito em jogo'),HEl('p','spell-effect',s.effect));const copy=button('Copiar para a ficha',async()=>{try{await navigator.clipboard.writeText([s.name,n.name+' · '+s.tier,'Essência: '+s.points,'Mana: 0','Tipo: '+s.type,'Uso: '+s.limit,'Efeito: '+s.effect].join('\n'));copy.textContent='Copiado!'}catch{copy.textContent='Não foi possível copiar'}});wrap.append(copy);info.append(wrap)}
 search.oninput=()=>{query=search.value;showRows()};filter.onchange=()=>{tierFilter=filter.value;showRows()};showRows();showSkill()
}

$('expandAll').onclick=openEveryElement;
for(const n of ELEMENTS){const o=HEl('option','',n.name+' · '+n.kind);o.value=n.id;$('goElement').append(o)}
$('goElement').onchange=()=>{const id=$('goElement').value;if(id)choose(id,false);$('goElement').value=''};
let initialized=false;
const resize=()=>{const r=svg.getBoundingClientRect();if(!r.width||!r.height)return;const changed=W!==r.width||H!==r.height||!initialized;if(!changed)return;initialized=true;W=r.width;H=r.height;svg.setAttribute('viewBox','0 0 '+W+' '+H);if(expanded.size===1)fitSector([...expanded][0]);else fit()};
renderTree();renderDetails();new ResizeObserver(resize).observe(svg);
const tabs=document.getElementById('treeTypeTabs'),elemental=document.getElementById('elementalTreePanel'),martial=document.getElementById('martialTreePanel');
function show(kind){const on=kind==='martial';elemental.hidden=on;martial.hidden=!on;document.getElementById('openCalc').hidden=on;for(const b of tabs.querySelectorAll('button'))b.setAttribute('aria-pressed',String(b.dataset.tree===kind));if(on)requestAnimationFrame(resize)}
for(const b of tabs.querySelectorAll('button'))b.onclick=()=>show(b.dataset.tree);
show(new URLSearchParams(location.search).get('arvore')==='marcial'?'martial':'elemental');
})();
