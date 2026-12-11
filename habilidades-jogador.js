/* Ficha marcial, regras de ataque e cura. */
window.ParagonAbilities=(()=>{
const all=window.PARAGON_MARTIAL.flatMap(b=>b.skills.map(s=>({...s,base:b.id,baseName:b.name,color:b.color,uses:s.limit==='Permanente'?0:Number(s.limit.split(' ')[0])})));
const modes={"ofensiva:0":"add1","ofensiva:2":"add1","ofensiva:4":"weapon","ofensiva:5":"weapon","ofensiva:6":"add1","ofensiva:7":"weapon","ofensiva:8":"numbered","ofensiva:9":"add2","defesa:5":"weapon","mobilidade:4":"weapon","mobilidade:9":"weapon","precisao:0":"weapon","precisao:1":"weapon","precisao:2":"weapon","precisao:3":"weapon","precisao:4":"add2","precisao:5":"weapon","precisao:6":"weapon","precisao:7":"weapon","precisao:8":"weapon","precisao:9":"two","tatica:4":"weapon","tatica:6":"weapon"},heals={"jardim-do-eden:agua:6":[8,1],"jardim-do-eden:agua:9":[20,3],"jardim-do-eden:gelo:6":[12,1],"jardim-do-eden:luz:2":[8,1],"jardim-do-eden:luz:5":[15,2],"jardim-do-eden:luz:7":[28,3],"jardim-do-eden:natureza:2":[10,1],"jardim-do-eden:natureza:6":[18,2],"jardim-do-eden:fenix:1":[10,1],"jardim-do-eden:fenix:5":[18,2],"jardim-do-eden:fenix:8":[24,1],"jardim-do-eden:alma:0":[24,1],"jardim-do-eden:alma:5":[40,3],"jardim-do-eden:alma:9":[75,4],"cidadela-sem-sol:agua:6":[4,1],"cidadela-sem-sol:agua:9":[7,3],"cidadela-sem-sol:agua:14":[3,1]};
const map=new Map(all.map(s=>[s.id,s]));
const mode=s=>modes[s.id.slice(8)]||'';
const available=(s,state)=>s.uses===0?Infinity:Math.max(0,s.uses-(state?.used?.[s.id]||0));
function variants(s,raw){const a=window.EdenAttackUI.arr(raw),m=mode(s),eligible=a.map((v,i)=>v>0&&v+(m==='add2'?2:1)<=999&&(m!=='numbered'||v>=2)?i:-1).filter(i=>i>=0);if(!m||!a.some(Boolean))return null;if(m==='weapon')return {base:a,count:0,eligible:[]};const count=m==='two'?Math.min(2,eligible.length):1;if(!count||eligible.length<count)return null;return {base:a,count,eligible}}
function modified(s,raw,cells){const config=variants(s,raw);if(!config||cells.length!==config.count||new Set(cells).size!==cells.length||cells.some(i=>!config.eligible.includes(i)))return null;const a=config.base.slice();for(const i of cells)a[i]+=mode(s)==='add2'?2:1;return a}
const healRule=(world,id)=>heals[world+':'+id.slice(6)]||null;
// Prefer cells where reduction actually preserves health/protection, without inventing damage.
const defenseCap=id=>id==='marcial:defesa:1'?1:id==='marcial:defesa:9'?2:id==='marcial:mobilidade:8'?-1:0;
function defenseCells(raw,target,cap,preferred=null){
 const hits=window.EdenAttackUI.arr(raw),out=Array(81).fill(0);
 if(cap<0)return out;
 const capacity=i=>Array.isArray(target?.current)&&target.current.length===81?Math.max(0,Number(target.current[i])||0)+Math.max(0,Number(target.protection?.[i])||0):hits[i];
 const rank=i=>{const damage=hits[i]-out[i],hp=capacity(i);return [damage>0&&damage<=hp?1:0,hp>0?1:0,Math.min(damage,hp),damage,-i]};
 const cmp=(a,b)=>{const x=rank(a),y=rank(b);for(let j=0;j<x.length;j++)if(x[j]!==y[j])return y[j]-x[j];return 0};
 for(let k=0;k<cap;k++){const eligible=hits.map((v,i)=>v>out[i]?i:-1).filter(i=>i>=0);if(!eligible.length)break;const i=k===0&&eligible.includes(preferred)?preferred:eligible.sort(cmp)[0];out[i]++}
 return out
}
return {all,map,mode,available,variants,modified,healRule,defenseCap,defenseCells};
})();
