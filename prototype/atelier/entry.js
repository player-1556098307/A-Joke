'use strict'
;(()=>{
const {icon,e,face,actor,hero,art}=K, featured=['mightgai','emiya','hashirama','caster']
const ids=[...new Set([...featured,...Object.keys(CAST)])]
const grades=['全部','S','A','B','C']
const themes=['鲸游云海','悬浮深海','蚀日尖塔','逆向阶梯']
K.theme=s=>({accent:['#ffd36f','#89f4db','#ffc48a','#ffdea2'][s.theme],pigment:['#2449a8','#b63832','#a91c45','#6341ae'][s.theme],name:themes[s.theme]})
const btn=(act,html,css='',disabled=false,label='')=>`<button class="${css}" data-do="${act}" ${disabled?'disabled':''} ${label?'aria-label="'+e(label)+'"':''}>${html}</button>`
const smallTag=(text,cls)=>`<span class="en-stripe ${cls||''}">${text}</span>`
function activeId(s){
 if(s.id==='T01'&& !s.coop)return K.squad?.(s)[s.slot]?.id||s.char
 return s.preview||s.char
}
function heading(id,gate){
 let c=CAST[id]
 return `<span class="en-banner">${e(c.name)}</span>${c.full.match(/[（](.+?)[）]/)?.[1]?smallTag(gate?'八门全开':c.full.match(/[（](.+?)[）]/)[1],'en-sub'):''}`
}
K.selection=function(s,room=false){
 const {accent,pigment}=K.theme(s), current=activeId(s),c=CAST[current]
 let options=s.practice&&!room?featured:ids
 if(room)options=[...options].sort((a,b)=>grades.indexOf(CAST[a].grade)-grades.indexOf(CAST[b].grade))
 let show=options.filter(id=>s.grade==='全部'||CAST[id].grade===s.grade)
 const full=s.full,gate=s.gate&&current==='mightgai',id=gate?'mightgai_gate':current
 const bg=(room?'room':'')+(full?'full':room?'':'pick')
 return `<div class="en-select ${room?'en-shared':''} ${full?'en-full':''}" style="--en-accent:${accent};--en-paint:${pigment};background-image:url('art/${bg}${s.theme}.webp')">
  ${room?'':`<div class="en-select-top">${btn('M02',icon('back')+' 返回','en-back')}<b>经典对战</b>${btn('demo',icon(s.practice?'users':'play',17)+(s.practice?' 自由选人':' 四人演练'),'en-back')}</div>`}
  <div class="en-left">
    <div class="en-grades">${grades.map(g=>btn('grade:'+g,g,s.grade===g?'active':'',g!=='全部'&&!options.some(id=>CAST[id].grade===g))).join('')}</div>
    <div class="en-roster ${s.practice&&!room?'en-demo':''}" data-scroll="roster">${show.map(i=>{
      let card=CAST[i],sel=i===current,role=card.role.split(' / ')[0]
      return btn('pick:'+i,`<span class="en-photo" data-role="${role}">${face(i,s.practice&&!room?122:69)}</span><i>${card.grade}</i>${sel?'<b>'+icon('check',15)+'</b>':''}<strong>${card.name}</strong><small>${card.role.split(' / ').slice(0,2).join(' / ')}</small>`,sel?'sel':'',false,card.full)
    }).join('')}</div>
  </div>
  <div class="en-main">${hero(id,full?300:295,full?(room?369:491):room?306:397,full)}</div>
  <div class="en-name">${heading(current,gate)}</div>
  ${full?`<div class="en-gallery">${current==='mightgai'?btn('gateLook',icon('repeat',18)+(gate?' 夏日限定':' 八门全开')):''}${btn('expand',icon('back',18)+' 查看技能')}</div>`:
  `<div class="en-info">
     <div class="en-portrait">${btn('previewPose',actor(current,78,s.pose||0)+icon('play',15),'',false,'动作预览')}</div>
     <div class="en-bio">${smallTag(c.grade+' 级')}<strong>${c.role.split(' / ').slice(0,2).join(' / ')}</strong>${btn('expand',icon('expand',15)+' 立绘','en-back')}</div>
     <div class="en-health"><span>生命<b>${c.hp}</b></span><span>普攻<b>${c.skills[0].cost} 气</b></span><span>射程<b>${c.skills[0].reach}</b></span></div>
     <div class="en-ruler">${smallTag('技能 '+String(c.skills.length).padStart(2,'0'))}<i></i><button class="en-more" hidden aria-label="翻阅技能"></button></div>
     <div class="en-skills" data-scroll="skills-${current}">${c.skills.map(k=>`<div class="en-skill">${art(k.art,46)}<div><div><strong>${e(k.short)}</strong><i>${k.passive?'被动':(k.limited?'限定 · ':'')+(k.reach==='全场'?'全场':'射程 '+k.reach)+' · '+k.cost+' 气'}</i></div><p>${e(k.desc)}</p></div></div>`).join('')}</div>
   </div>`}
  ${room?'':`<div class="en-ai"><strong>AI 对手<small>${s.practice?'固定三名对手':'随机分配角色'}</small></strong>${btn('count:-1',icon('minus',24),'',s.practice||s.count<=2,'减少 AI 对手')}<b>${s.count-1}</b>${btn('count:1',icon('plus',24),'',s.practice||s.count>=8,'增加 AI 对手')}</div>
   ${btn('startClassic',`${icon('sword',26)}<strong>${s.practice?'开始演练':'开始对战'}</strong><i>共 ${s.count} 人 ${icon('play',14)}</i>`,'en-go')}`}
 </div>`
}
const volumeDefaults=[60,75,44,45]
function initialize(s,id){
 Object.assign(s,{full:id==='C04',scrollPick:id==='C02'||id==='C03'||id==='C04'||id==='U05',practice:id==='C05',gate:false,pose:0,preview:null,sfx:true,clock:60,animation:1,aiSpeed:'快',difficulty:'普通',volumes:[...volumeDefaults],menuTab:0})
 if(id==='C02')Object.assign(s,{grade:'S',char:'oberon'})
 if(id==='C03')s.char='big_herta'
 if(id==='C04')s.char='oberon'
}
function enter(s,id){
 if(!['N04','T01','C01'].includes(id))return
 Object.assign(s,{grade:'全部',preview:'',full:false,practice:false,gate:false,pose:0})
 if(id==='C01')Object.assign(s,{char:'mightgai',count:4,group:null,result:'win'})
}
function input(s,key,val){
 switch(key){
 case 'demo':s.practice=!s.practice
   if(s.practice){s.prevCount=s.count;s.count=4;if(!featured.includes(s.char))s.char=featured[0]}
   else s.count=s.prevCount||4
   s.grade='全部';s.gate=false;s.full=false;break
 case 'count':s.count=Math.max(2,Math.min(8,s.count+Number(val)));break
 case 'pick':
   if(s.id==='T01'||s.id==='N04')return
   s.char=val;s.pose=0;s.gate=false;break
 case 'grade':
   s.grade=val
   if(s.id[0]==='C'&&val!=='全部'&&CAST[s.char].grade!==val)s.char=(s.practice?featured:ids).find(i=>CAST[i].grade===val)||s.char
   s.gate=false;s.pose=0;break
 case 'gateLook':s.gate=!s.gate;break
 case 'expand':s.full=!s.full;s.gate=false;break
 case 'previewPose':s.pose=s.pose%7+1;K.later(()=>{s.pose=0},900);break
 case 'startClassic':
   s.group=s.practice?[s.char,...featured.filter(i=>i!==s.char)]:null
   s.mode='classic';s.result='win';K.go('B01');break
 default:return
 }
 return true
}
function after(s){
 for(const pane of document.querySelectorAll('.en-info')){
  const btn=pane.querySelector('.en-more'),list=pane.querySelector('.en-skills')
  function cue(){
    const bottom=list.scrollTop+list.clientHeight>=list.scrollHeight-2
    btn.hidden=list.scrollHeight<=list.clientHeight+2
    const label=bottom?'回到顶部':'更多技能'
    btn.innerHTML=label+icon('arrow',15)
    btn.classList.toggle('up',bottom)
    btn.setAttribute('aria-label',label)
  }
  btn.onclick=()=>{
    const end=list.scrollTop+list.clientHeight>=list.scrollHeight-2
    const top=end?0:list.scrollTop+list.clientHeight*.8
    for(const other of document.querySelectorAll('.en-skills'))other.scrollTo({top,behavior:s.reduced?'instant':'smooth'})
  }
  list.onscroll=cue
  cue()
  document.fonts.ready.then(()=>{if(list.isConnected)cue()})
 }
 if(!s.scrollPick)return
 s.scrollPick=false
 for(const el of document.querySelectorAll('.en-roster button.sel')){
   const parent=el.parentElement
   if(el.getBoundingClientRect().bottom>parent.getBoundingClientRect().bottom)el.scrollIntoView({block:'nearest'})
 }
}
modules.push({init:initialize,enter,after,view(s){if(s.id[0]==='C')return K.selection(s)},handle:input,back(s){
 if(s.full){s.full=false;return true}
 if(s.id[0]==='C'){K.go('M02');return true}
}})
})()
