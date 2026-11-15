import {createViewer} from './viewer.js';
const get=id=>document.getElementById(id), status=get('status');
const fields=await fetch('./appearance.json').then(r=>r.json());
const defaults=Object.fromEntries(fields.map(f=>[f.key,f.default]));
const storageKey='yuanyuan.appearance.v1';
let profile={...defaults}, viewer, playing=!matchMedia('(prefers-reduced-motion: reduce)').matches;
let group=fields[0].group;
try {
  const saved=JSON.parse(localStorage.getItem(storageKey))||{};
  for(const f of fields){
    if(f.kind==='color' ? /^#[a-f0-9]{6}$/i.test(saved[f.key]) : Number.isFinite(saved[f.key])&&saved[f.key]>=f.min&&saved[f.key]<=f.max)profile[f.key]=saved[f.key];
  }
} catch {}
function apply(){
  viewer?.setProfile(profile);
  try{localStorage.setItem(storageKey,JSON.stringify(profile));status.textContent='造型已暫存於此瀏覽器';}catch{status.textContent='可匯出保存目前造型';}
}
function section(){
  for(const b of get('chapters').children)b.setAttribute('aria-pressed',b.textContent===group);
  const node=get('parameters');node.replaceChildren();
  const heading=document.createElement('h3');heading.textContent=group;node.append(heading);
  for(const f of fields.filter(x=>x.group===group)){
    const row=document.createElement('div');row.className='field';node.append(row);
    if(f.kind==='color'){
      row.className='colour-row';
      row.innerHTML='<label></label><span class="color-tools"><output></output><input type="color"></span>';
      const input=row.querySelector('input'),label=row.querySelector('label'),o=row.querySelector('output');
      input.id=f.key;label.htmlFor=f.key;label.textContent=f.title;input.value=profile[f.key];o.textContent=profile[f.key].toUpperCase();
      input.oninput=()=>{profile[f.key]=input.value;o.textContent=input.value.toUpperCase();apply();};continue;
    }
    const factor=f.kind==='angle'?1:100, units={scale:'%',offset:'cm',angle:'°'}[f.kind];
    row.innerHTML='<label></label><span><input type="number" class="precise"> <span class="units"></span></span><input type="range">';
    const [number,slider]=row.querySelectorAll('input'),label=row.querySelector('label');
    label.textContent=f.title;slider.id=f.key;label.htmlFor=f.key;row.querySelector('.units').textContent=units;
    for(const el of [number,slider]){el.min=Math.round(f.min*factor);el.max=Math.round(f.max*factor);el.step=Math.round(f.step*factor);el.value=Math.round(profile[f.key]*factor);}
    number.setAttribute('aria-label',f.title+'數值');
    function change(el){
      if(el.value===''||!Number.isFinite(el.valueAsNumber))return;
      const v=Math.min(Number(slider.max),Math.max(Number(slider.min),Math.round(el.valueAsNumber)));
      number.value=slider.value=v;profile[f.key]=v/factor;apply();
    }
    slider.oninput=()=>change(slider);number.onchange=()=>{change(number);number.value=slider.value;};
  }
}
for(const name of new Set(fields.map(x=>x.group))){const b=document.createElement('button');b.textContent=name;b.onclick=()=>{group=name;section();};get('chapters').append(b);}
get('reset').onclick=()=>{profile={...defaults};section();apply();};
get('reference-size').onclick=()=>{const large=get('reference').classList.toggle('large');get('reference-size').setAttribute('aria-label',large?'縮小原圖':'放大原圖');};
document.querySelectorAll('[data-view]').forEach(b=>b.onclick=()=>{viewer?.setView(b.dataset.view);document.querySelectorAll('[data-view]').forEach(x=>x.setAttribute('aria-pressed',x===b));});
function animate(){viewer?.setPlaying(playing);get('play').textContent=playing?'Ⅱ　暫停動作':'▷　播放動作';get('play').setAttribute('aria-pressed',playing);}
get('clip').onchange=e=>viewer?.setClip(e.target.value);
get('play').onclick=()=>{playing=!playing;animate();};
const serialise=()=>JSON.stringify({format:'yuanyuan-appearance',version:2,profile});
get('export').onclick=()=>{const url=URL.createObjectURL(new Blob([serialise()],{type:'application/json'}));const a=document.createElement('a');a.href=url;a.download='yuanyuan-appearance.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),10000);status.textContent='已匯出 · 可在小店設定匯入';};
get('copy').onclick=async()=>{try{await navigator.clipboard.writeText(serialise());status.textContent='已複製 · 可在小店設定貼上';}catch{status.textContent='瀏覽器無法複製，請使用「匯出遊戲造型」。';}};
section();animate();
try{viewer=await createViewer(get('viewport'));viewer.setProfile(profile);viewer.setClip(get('clip').value);viewer.setView(document.querySelector('[data-view][aria-pressed=true]').dataset.view);animate();status.textContent='3D 模型已載入';}
catch(error){status.classList.add('error');status.textContent='模型載入失敗，請重新整理並確認 WebGL 可用。';console.error(error);}
