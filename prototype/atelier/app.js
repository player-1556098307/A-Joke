'use strict'
;(()=>{
const $=x=>document.querySelector(x), params=new URLSearchParams(location.search)
const raw=params.has('raw'), stage=$('#stage'), bar=$('#bar'), dock=$('#dock')
const cfg={main:'b',alt:'a',shared:['R04','N01','N04','T01','T06','T08','T14','D14']}
const ui={variant:[cfg.main,cfg.alt].includes(params.get('v'))?params.get('v'):cfg.main,compare:false,ratio:'auto',safe:false,raw,clock:false}
document.body.classList.toggle('raw',raw)
const catalog=Object.fromEntries(CATALOG.map(r=>[r[0],r]))
let noteTimer,transition,epoch=0
const scrollMemory={}
const s={}
function reset(id){
  clearTimeout(transition)
  clearTimeout(noteTimer)
  for(let k of Object.keys(s))delete s[k]
  s.epoch=++epoch
  Object.assign(s,{id,mode:id[0]==='N'?'net':id[0]==='T'?'tower':'classic',result:'win',times:[...K.times],count:id[0]==='R'||id[0]==='D'?8:4,char:'mightgai',theme:1,grade:'全部',
    filter:'全部模式',nick:'云海旅人',server:'',code:'',query:'',limit:4,page:1,line:0,death:false,floor:1,forge:-1,seconds:12,modal:'',reduced:false})
  for(const m of modules)m.init?.(s,id)
}
function go(id,fields={}){
  if(!catalog[id])return
  clearTimeout(transition)
  s.modal=''
  Object.assign(s,fields,{id})
  if(id==='T06')s.line=0
  if(id==='N01')s.mode='net'
  if(id==='T01')s.mode='tower'
  if(id==='C01')s.mode='classic'
  if(id==='D14')s.forge=-1
  for(const m of modules)m.enter?.(s,id)
}
function toast(text){
  clearTimeout(noteTimer)
  document.querySelectorAll('.k-toast').forEach(el=>el.remove())
  document.querySelectorAll('.scene').forEach(el=>el.insertAdjacentHTML('beforeend',`<div class="k-toast" role="status">${K.e(text)}</div>`))
  noteTimer=setTimeout(()=>document.querySelectorAll('.k-toast').forEach(el=>el.remove()),1950)
}
function later(fn,ms){clearTimeout(transition);transition=setTimeout(()=>{fn();draw()},ms)}
function direct(id){
 const prefs={}
 if(!raw&&s.id)for(const field of ['theme','animation','aiSpeed','difficulty','sfx','clock','volumes','reduced'])prefs[field]=s[field]
 reset(id)
 Object.assign(s,prefs)
 draw()
}
function fit(){
  for(const el of stage.children){
    const gutter=ui.safe?36:0
    const ratio=ui.ratio==='auto'?el.clientWidth/el.clientHeight:Number(ui.ratio)
    const w=Math.min(el.clientWidth,el.clientHeight*ratio),h=w/ratio
    const scale=Math.min((w-gutter*2)/960,(h-gutter)/540)
    el.style.setProperty('--zoom',Math.max(.1,scale))
    el.style.setProperty('--dpr',devicePixelRatio||1)
    el.style.setProperty('--w',w+'px')
    el.style.setProperty('--h',h+'px')
  }
}
const btn=(act,label,css='',disable=false)=>`<button class="k-btn ${css}" data-do="${act}" ${disable?'disabled':''}>${label}</button>`
const modal=(title,body,buttons)=>`<div class="k-overlay"><section class="k-modal" role="dialog" aria-modal="true"><h2>${title}</h2>${body}<div class="k-ops">${buttons}</div></section></div>`
function forgeNotes(){
 const actor=K.forgePlayer(s)
 const rows=K.forgeSkills(s).map(f=>`<article>${K.art(f.art,49)}<div><strong>${K.e(f.name)}</strong><p>${K.e(f.detail||f.desc)}</p></div></article>`).join('')
 return `<div class="k-overlay"><section class="k-modal forge-notes" role="dialog" aria-modal="true"><h2>圣剑锻造　/　${K.e(actor.name)}</h2>
 <p>卡斯特指定一项技能。此次施放免费，不计入限定次数，选择目标时忽略射程。</p>
 <div class="forge-scroll" tabindex="0">${rows}</div>${btn('close',K.icon('back',17)+'返回选择','prime')}</section></div>`
}
function modalView(v){
  if(s.modal==='forgeNotes')return forgeNotes()
  if(s.modal==='server')return modal('游戏服务器',`<label>与好友使用同一地址<input data-field="server" placeholder="留空使用默认服务器" value="${K.e(s.server)}" maxlength="128"></label>`,btn('close','完成','prime'))
  return modules.map(m=>m.modal?.(s,v)).find(Boolean)||''
}
function draw(){
  const id=s.id,shared=cfg.shared.includes(id)
  const variants=ui.compare&&shared?[cfg.main,cfg.alt]:[shared?ui.variant:cfg.main]
  const views=variants.map(v=>{
    const overlay=modalView(v)
    const page=modules.map(m=>m.view?.(s,v)).find(Boolean)||VARIANTS[v](id,s,K)
    const html=id==='D14'?page+btn('forgeNotes',K.icon('book',17)+'技能说明','forge-help'):page
    return `<div class="frame" style="--ambient:url('${K.src}${id[0]==='T'?'tower_entry.png':'atlas_land.png'}')"><div class="scene v-${v} id-${id} ${s.reduced?'reduced':''}" data-v="${v}">${overlay?'<div style="position:absolute;inset:0" inert>'+html+'</div>'+overlay:html}</div></div>`
  })
  const prior=document.activeElement?.closest('.scene'),last=prior?.dataset.v,focus=document.activeElement?.dataset.do
  const offsets={}
  for(const el of stage.querySelectorAll('.scene [data-scroll]'))offsets[el.dataset.scroll]=el.scrollTop
  for(const [key,pos] of Object.entries(offsets))if(key.startsWith('skills-'))scrollMemory[key]=pos
  const next=stage.querySelector('.scene')?.classList.contains('id-'+id)
  if(!next||stage.dataset.grade!==s.grade||stage.dataset.demo!==String(s.practice))offsets.roster=0
  stage.dataset.grade=s.grade
  stage.dataset.demo=String(s.practice)
  stage.classList.toggle('dual',views.length>1)
  stage.classList.toggle('safe',ui.safe)
  stage.innerHTML=views.join('')
  if(location.hash!=='#'+id)history.replaceState(null,'','#'+id)
  if(!raw)window.review?.render()
  fit()
  for(const el of stage.querySelectorAll('.scene [data-scroll]'))el.scrollTop=offsets[el.dataset.scroll]??scrollMemory[el.dataset.scroll]??0
  if(last&&focus){
    const same=stage.querySelector(`.v-${last} [data-do="${CSS.escape(focus)}"]:enabled:not([inert] *)`)
    if(same)same.focus({preventScroll:true})
  }
  for(const m of modules)m.after?.(s)
}
function action(act){
  const [key,val,...more]=act.split(':')
  let note=''
  if(modules.some(m=>m.handle?.(s,key,val,more))){draw();return}
  if(catalog[key])go(key)
  else switch(key){
    case 'server':s.modal='server';break
    case 'close':s.modal='';break
    case 'limit':s.limit=Math.max(2,Math.min(8,s.limit+Number(val)));break
    case 'refresh':s.page=1;note='房间列表已刷新';break
    case 'filter':{let f=['全部模式','自由混战','2 对 2'];s.filter=f[(f.indexOf(s.filter)+1)%3];s.page=1;break}
    case 'page':s.page=K.list({...s,page:s.page+Number(val)}).page;break
    case 'advance':s.line++;break
    case 'skip':s.line=K.lines(s).length;break
    case 'forgeNotes':s.modal='forgeNotes';break
    case 'forge':{
      const index=Number(val),ability=K.forgeSkills(s).find(f=>f.index===index)
      if(!ability)return
      if(ability.target)s.forge=index
      else if(K.resolveForge(s,index))s.forge=-1
      break}
    case 'forgeBack':s.forge=-1;break
    case 'forgeTarget':
      if(s.forge<0||s.id!=='D14')return
      if(!K.resolveForge(s,s.forge,val))note='这个目标已不可选，请重新选择'
      break
    default:return
  }
  draw()
  if(note)toast(note)
}
stage.addEventListener('click',ev=>{let b=ev.target.closest('[data-do]');if(b&&!b.disabled)action(b.dataset.do)})
stage.addEventListener('input',ev=>{
  let f=ev.target.dataset.field
  if(!f)return
  s[f]=ev.target.value
  for(const twin of stage.querySelectorAll(`[data-field="${CSS.escape(f)}"]`))if(twin!==ev.target)twin.value=s[f]
  if(f==='query'&&!ev.isComposing){
    s.page=1
    let v=ev.target.closest('.scene').dataset.v,pos=ev.target.selectionStart
    draw();let field=stage.querySelector(`.v-${v} [data-field="query"]`);field?.focus();field?.setSelectionRange(pos,pos)
  }
})
window.addEventListener('resize',fit)
window.addEventListener('hashchange',()=>{let id=location.hash.slice(1);if(catalog[id])direct(id)})
Object.assign(K,{s,ui,cfg,catalog,reset,go,action,toast,later,btn,modal,draw,direct,fit})
direct(catalog[location.hash.slice(1)]?location.hash.slice(1):'R04')
})()
