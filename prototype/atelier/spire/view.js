'use strict'
;(()=>{
const {e,icon,face,cell}=K
const keeper='神官 · 梅塔特隆'
const roster=s=>s.squad.filter(Boolean)
const own=s=>s.squad.findIndex(p=>p?.me)
const who=p=>CAST[p?.id]?.name||p?.nick||'未选角色'
const copy=structuredClone
const num=n=>String(n).padStart(2,'0')
const notify=msg=>requestAnimationFrame(()=>K.toast(msg))
const btn=(act,label,cls='',disabled=false)=>`<button data-do="${act}" class="${cls}"${disabled?' disabled':''}>${label}</button>`
const badge=title=>`<span class="bp-signature"><i></i><b>${title}</b><i></i></span>`
const crown='<i class="bp-seal bp-seal2" aria-hidden="true"></i>'

// In the order used by SkillArt.BLESSINGS. The last two flags are elite and unique.
const pool=[
 ['blade_power','锋刃之力','造成伤害 +1'],
 ['charge_bonus','蓄锐','每次聚气额外获得 1 气',0,1],
 ['clone','影分身','开局获得 1 个影分身',0,1],
 ['swift','神速','开局获得 2 点气'],
 ['protect','庇护','开局获得 2 点护盾'],
 ['vitality','生机','生命上限 +1'],
 ['blade_power_2','锋芒','造成伤害 +2',1],
 ['shield_wall','坚壁','受到伤害 -0.5',1,1],
 ['regen','回生','行动开始时回复 1 点生命',0,1],
 ['regen_2','再生','行动开始时回复 2 点生命',1,1],
 ['swift_2','疾风','开局获得 5 点气',1],
 ['vitality_2','龙血','生命上限 +3',1],
 ['lifesteal','嗜血','造成伤害时回复 1 点生命',0,1],
 ['soul_slash','斩魂','获得一次性技能\n对一名敌人造成 5 点伤害',0,1],
 ['spring','回春','获得一次性技能\n自身回复 5 点生命',0,1],
 ['protect_2','铁壁','开局获得 5 点护盾',1],
 ['immortal_medal','免死金牌','抵挡一次致命伤害，保留 1 血\n触发后消失，可再次获得',0,1],
 ['pojun','破军','普攻有 50% 的概率\n造成双倍伤害',1,1],
 ['bati','霸体','免疫麻痹、击飞、封技\n与无法选择效果',1,1],
 ['niepan','涅槃','阵亡时以半血复活\n触发后消失，可再次获得',1,1]
].map(([id,name,desc,elite,unique],i)=>({id,name,desc,elite,unique,i}))
const gifts=Object.fromEntries(pool.map(b=>[b.id,b]))
const art=(b,d)=>cell('cel_'+num(1+Math.floor(b.i/4)),b.i%4,2,2,d)
const entry={
 4:['第四层。那里住着个被怨恨养大的亡灵。','他以为自己还是王——其实只是塔养的狗。给它一根骨头，它就替塔守门。','别被他身上的铁甲吓到。那身甲胄早就锈进肉里了。卸都卸不下来。'],
 8:['第八层。有个少年在那儿做梦。','他以为仙人模式能救他——但塔里没有自然之力。他的螺旋丸在这里转不了几圈。','说起来，他跟我讲过一句话……算了。你已经走上来了，不必听死人说的废话。'],
 12:['第十二层。最后一个守门人。','那个人等着你很久了——不是因为他想赢，而是因为他想死在你手里。','他比谁都聪明。聪明到知道这塔里没有出路，只有死路。所以他想让死路短一点。','……别心软。他不会的。'],
 16:['到了。','这塔有十六层，一百零六个人死在下面。你是第一个走到这里的。','上面坐着的东西——它不是人，也不是神。它是塔本身长出来的意志。','他管自己叫宙斯。像那个丢了雷霆的旧神。不过他没有雷霆。他有的是整座塔。','你杀不死他。你只能让他换一身皮。','——去吧。他等了很久了。']
}
const lastWords={
 4:['（破败王者的铁甲碎裂，露出下面空洞的躯壳）','我的……王座……不是……你们的……','铁甲坍塌的回声在塔壁间回荡了很久。仇恨在他身上留下了比铁更硬的壳。现在，壳碎了，人也不见了。'],
 8:['（仙人鸣人的螺旋丸在掌心慢慢消散）','下一次……螺旋丸……一定……','金色的查克拉像萤火虫一样散尽。少年闭上了眼——仿佛只是在他的梦里，睡了一小会儿。'],
 12:['（司马懿缓缓坐下，整理衣冠）','天命……不过如此。','你替我看一眼……塔顶……','他笑了一下。那笑容里没有怨恨，只有一种看透了所有棋局之后的、近乎温柔的无趣。']
}
const low={
 4:['（铁甲裂纹中渗出暗红色的光——那不是血，是怨恨本身在燃烧）','不……这不可能！我才是——'],
 8:['（仙人模式的金光开始溃散，少年终于从梦中惊醒）','我……我还是不够强吗……'],
 12:['（司马懿的笑容没有变，但眼底的算计终于出现了裂痕）','雕虫小技……（他的声音在抖）']
}
const phase=['（宙斯的身体像碎掉的镜子一样剥落——但碎片没有落地，它们在空中重新拼合）','你以为塔只有一层皮？','我是这座塔。你拆掉我的壳，塔还是塔。','——再来。','……他没在开玩笑。这不是复活，是同一座塔换了一面墙。','别松手。他现在有三只手了。']
const victory=['……你出来了。','一百零六个人走进去。你是第一个走出来的。','（合上天书）','……不，我什么都没写。这本天书，从来只记录死者。','活人不需要我记。','（梅塔特隆第一次抬眼看你）','走吧。别再回来。']
function story(s){
 if(s.id==='T07')return [entry[s.floor],keeper]
 if(s.id==='T09')return [[K.lines(s).at(-1)],keeper]
 if(s.story==='phase')return [phase,s.line<4?s.line?'宙斯':'旁白':keeper]
 if(s.story==='clear')return [victory,keeper]
 if(s.story==='down')return [['又一个人倒下了。塔的墙壁似乎在收缩。'],'旁白']
 const lines=(s.story==='lost'?lastWords:low)[s.floor]
 return [lines,!s.line||s.story==='lost'&&s.line===lines.length-1?'旁白':K.guard(s).split('（')[0]]
}
function save(s,pending=false){
 if(s.coop)return
 s.saved=s.floor
 s.checkpoint=copy({floor:s.floor,squad:s.squad,gifts:s.gifts,blessed:s.blessed,pending:pending&&!s.web,reward:pending&&!s.web?s.reward:null})
}
function resume(s){
 const cp=copy(s.checkpoint)
 Object.assign(s,{squad:cp.squad,floor:cp.floor,gifts:cp.gifts,blessed:cp.blessed,reward:cp.reward,boss2:false,coop:false,mode:'tower',webTower:!!s.web})
 s.slot=own(s)
 s.char=s.squad[s.slot].id
 K.go(cp.pending&&!s.web?'T12':s.web?'T08':'T07')
}
function start(s){
 Object.assign(s,{floor:1,gifts:[],blessed:[[],[],[]],usedGift:'',story:'',boss2:false,reward:null,death:false,swap:-1,mode:'tower',webTower:!!s.web})
 s.squad.forEach((p,i)=>{if(p&&!p.id)p.id=['minato','sakura','emiya'][i]})
 s.slot=own(s)
 s.char=s.squad[s.slot].id
 save(s)
 K.go(s.web||s.coop?'T08':'T07')
}
K.startTower=(s,members)=>{
 Object.assign(s,{web:true,coop:true,squad:Array.from({length:3},(_,i)=>members[i]||null)})
 start(s)
}
K.webTower=s=>{
 Object.assign(s,{web:true,webTower:true,coop:false,squad:[{id:s.char,nick:s.nick,me:true},null,null],slot:0})
 K.go('T01')
}
function room(s,host,code){
 const mine={id:host?'':s.char,me:true,host,nick:s.nick}
 const peer={id:'sakura',nick:'深海拾光',host:true}
 s.localSquad=copy(s.squad)
 K.go('T03',{mode:'tower',host,coop:true,slot:host?0:1,roomCode:code,swap:-1,preview:'',full:false,grade:'全部',squad:host?[mine,null,null]:[peer,mine,null]})
}
K.joinTower=(s,code)=>{room(s,false,code);return true}
function leave(s){
 s.squad=s.localSquad||[{id:s.char,nick:s.nick,me:true},null,null]
 Object.assign(s,{coop:false,host:true,localSquad:null,slot:own(s),swap:-1,preview:''})
 s.char=s.squad[s.slot].id
}
function lineup(s,key,v){
 const i=Number(v),p=s.squad[i],n=roster(s).length
 if(key==='pick'){
   s.swap=-1
   if(s.coop)s.slot=own(s)
   if(!s.squad[s.slot])s.squad[s.slot]=K.ai(v,s.slot+1)
   s.squad[s.slot].id=v
   if(s.squad[s.slot].me)s.char=v
   Object.assign(s,{pose:0,gate:false,preview:''})
   return
 }
 if(key==='slot'&&s.swap===-1){
   if(s.coop)s.preview=p?.id||''
   else s.slot=i
   s.pose=0;s.gate=false
   return
 }
 if(s.coop&&!s.host)return
 if(key==='toggleAI'){
   if(p&&!p.ai||s.coop&&i!==(p?n-1:n))return
   const id=['emiya','caster','minato'].find(id=>!s.squad.some(p=>p?.id===id))
   s.squad[i]=p?null:K.ai(id,i+1)
   if(s.slot===i&&p)s.slot=own(s)
   s.swap=-1;s.preview=''
   return
 }
 if(s.coop&&!p)return
 const j=s.swap
 if(j<0){s.swap=i;return}
 s.swap=-1
 if(j===i)return
 s.squad[i]=s.squad[j];s.squad[j]=p
 s.slot=s.coop?own(s):i
 s.preview='';s.gate=false
}
function init(s,id){
 s.towerCode=''
 s.checkpoint={floor:s.saved,squad:[{id:'mightgai',me:true,nick:s.nick},K.ai('emiya',1),null],
  gifts:['blade_power','protect','swift','charge_bonus','vitality','shield_wall'],
  blessed:[['blade_power','swift','shield_wall'],['protect','charge_bonus','vitality'],[]],pending:id==='T05'}
 s.blessed=s.squad.map((_,i)=>s.gifts.filter((_,j)=>j%3===i))
 if(id==='T03')s.roomCode='168168'
 if(id==='T05')s.offer='resume'
 if(id==='T10')s.story='phase'
 if(id==='T11')s.usedGift='spring'
 if(id==='T13'){
   s.coop=true
   s.squad[1]={id:'sakura',nick:'深海拾光'}
   prepareReward(s)
   claim(s,own(s),s.reward.options[1])
   s.reward.sample=true
 }
 if(/^T/.test(id))enter(s,id,true)
}
function enter(s,id,direct=false){
 if(id==='M02'){
   if(s.coop)leave(s)
   s.webTower=false
   return
 }
 if(!id.startsWith('T'))return
 s.mode='tower'
 s.revealed=-1
 if(id==='T01'){
   if(s.coop)leave(s)
   if(s.web&&!s.webTower){s.squad=[{id:s.char,nick:s.nick,me:true},null,null];s.slot=0}
   s.swap=-1
   s.char=s.squad[own(s)].id
   s.webTower=!!s.web
   return
 }
 if(id==='T04'||id==='T05'){
   s.modal=id
   s.connecting=false
   s.joinError=''
 }
 if(id==='T06')s.line=0
 if(id==='T07'){
   s.line=0
   save(s)
   if(!entry[s.floor])K.later(()=>K.go('T08'),s.reduced?1200:2300/(s.animation||1))
 }
 if(id==='T08'){
   if(!s.gifts.length)s.blessed=[[],[],[]]
   if(!s.boss2)save(s)
   if(!direct&&(s.coop||s.web))notify(`第 ${s.floor} 层　·　${K.guard(s)}`)
 }
 if(id==='T09'||id==='T10')s.line=0
 if(id==='T11')s.modal='T11'
 if(id==='T12'){
   prepareReward(s)
   if(s.reward.claimed[own(s)])K.go('T13')
   else save(s,true)
 }
 if(id==='T13')waitForTeam(s)
 if(id==='T14'){
   if(!s.coop){s.saved=0;s.checkpoint=null}
   if(!s.won&&!direct)s.deaths++
   s.death=!s.won
   if(s.web)K.go('R08',{webTower:true})
 }
}

// Stable hands make resume, rejoin and side-by-side comparison show the same three cards.
function drawGifts(s,seat){
 const elite=s.floor%4===0&&s.floor<16
 const seed=s.floor*3+seat*7
 const order=Array.from({length:20},(_,i)=>(seed+9*i)%20)
 const featured=elite?[4,19,13]:[0,16,3]
 const deck=seat===own(s)&&[1,4].includes(s.floor)?[...new Set([...featured,...order])]:order
 return deck.map(i=>pool[i]).filter(b=>(elite||!b.elite)&&(!b.unique||!s.gifts.includes(b.id))).slice(0,3).map(b=>b.id)
}
function claim(s,seat,id,auto=false){
 const r=s.reward
 if(!s.squad[seat]||r.claimed[seat]||!gifts[id]||gifts[id].unique&&s.gifts.includes(id))return
 r.claimed[seat]=id
 r.auto[seat]=auto
 s.gifts.push(id)
 s.blessed[seat].push(id)
}
function prepareReward(s){
 if(s.reward?.floor===s.floor)return
 s.reward={floor:s.floor,claimed:[],auto:[],remaining:s.times?.[5]||25}
 for(let i=0;i<own(s);i++)if(s.squad[i]?.ai)claim(s,i,drawGifts(s,i)[0])
 s.reward.options=drawGifts(s,own(s))
}
const waiting=s=>s.squad.findIndex((p,i)=>p&&!s.reward.claimed[i])
function waitForTeam(s){
 const i=waiting(s)
 if(i<0){
   K.later(()=>{
     s.floor++
     s.reward=null
     save(s)
     K.go(s.web||s.coop?'T08':'T07')
   },s.reduced?480:1150)
   return
 }
 if(s.reward.sample&&!K.ui.clock)return
 const ai=s.squad[i].ai
 K.later(()=>{
   if(s.id!=='T13'||s.modal)return
   claim(s,i,drawGifts(s,i)[0])
   waitForTeam(s)
 },ai?650:3300)
}
function choose(s,id,auto=false){
 const r=s.reward
 if(r.claimed[own(s)]||!r.options.includes(id)||!auto&&!s.reduced&&performance.now()<r.openAt)return
 claim(s,own(s),id,auto)
 K.go('T13')
}
function timeout(s){
 if(s.id==='T12'){
   choose(s,s.reward.options[0],true)
   return
 }
 s.reward.sample=false
 s.reward.remaining=0
 for(const [i,p] of s.squad.entries())if(p&&!s.reward.claimed[i])claim(s,i,drawGifts(s,i)[0],!p.ai)
 waitForTeam(s)
}
function played(s){
 if(s.id==='T07'){K.go('T08');return}
 if(s.story==='lost'){K.go('T12');return}
 if(s.story==='clear'){K.go('T14',{won:true});return}
 const {fight,round,seconds}=s
 K.go('T08',{boss2:s.story==='phase'||s.boss2})
 if(fight&&['down','low'].includes(s.story))Object.assign(s,{fight,round,seconds})
}
K.storySample=kind=>{
 const s=K.s
 if(s.id!=='T08'||s.coop||s.web||!low[s.floor]||kind==='clear'||kind==='down'&&!s.fight.team.some(p=>p.side==='友'))K.reset('T08')
 if(kind==='clear'){s.floor=16;s.boss2=true;K.go('T08')}
 if(kind==='low'){
   const enemy=s.fight.team.find(p=>p.side==='敌')
   if(enemy)enemy.hp=enemy.max/2
 }
 if(kind==='down'){
   const f=s.fight
   f.team=f.team.filter(p=>p!==f.team.find(q=>q.side==='友'))
   f.participants=f.team.map((_,i)=>i)
   f.phase='A02'
   f.owner=f.team.findIndex(p=>p.self)
 }
 K.go('T10',{story:kind})
 K.draw()
}
function dialogue(s){
 const [lines,speaker]=story(s)
 const markers=lines.map((_,i)=>`<i class="${i===s.line?'current':i<s.line?'done':''}"></i>`).join('')
 const choice=s.id==='T09'
 const text=`${badge(speaker)}<span class="bp-lines">${e(lines[s.line])}</span>`
 const index=`<span class="bp-progress" aria-hidden="true">${markers}</span><span class="bp-next">继续${icon('next',19)}</span>`
 return `${btn('advance',text+(choice?'':index),'bp-dialogue')}
   ${choice?`<nav class="tp-answer">${btn('T01',icon('back',18)+'返回组队','bp-quiet')}${btn('enterTower',crown+'进入尖塔<i></i>','bp-ticket')}</nav>`:''}
   ${btn('skip','跳过'+icon('next',18),'bp-quiet bp-skip')}`
}
function floorTitle(s){
 const active=s.floor
 const track=Array.from({length:16},(_,i)=>`<i class="${i+1===active?'here':i+1<active?'past':''}"></i>`).join('')
 return `<div class="tp-floor"><div>${crown}慈悲尖塔 <b>${num(active)}　/　16</b></div><div class="tp-track">${track}</div>
  <h1>第 <strong>${active}</strong> 层</h1><p>${active===16?'首领':entry[active]?'精英':'守层者'}<span>${e(K.guard(s))}</span></p></div>`
}
function between(s){
 if(!entry[s.floor])return btn('advance',floorTitle(s)+`<span class="tp-continue">点击继续${icon('next',18)}</span>`,'tp-travel')
 return `<div class="bp-gate tp-arrival">${floorTitle(s)}${dialogue(s)}</div>`
}
function incident(s){
 const type=s.story,[,speaker]=story(s)
 const enemy={4:'ruined_king',8:'naruto_sage',12:'sima_yi',16:'zeus_phase2'}[s.floor]
 const portrait=speaker===keeper?'tp-god':type==='down'?'tp-fallen':'tp-foe'
 const head={low:'守层者负伤',down:'队友阵亡',lost:'守层者退场',phase:'第二阶段',clear:'征服尖塔'}[type]
 const name=type==='down'?who(roster(s).find(p=>!p.me)):type==='clear'?'十六层全部通过':K.guard(s)
 const guard=type==='down'?K.hero(roster(s).find(p=>!p.me)?.id||s.char,330,404):''
 const team=K.towerTeam(s)
 if(type==='low')team.at(-1).hp=team.at(-1).max/2
 if(type==='down'){const ally=team.find(p=>p.side==='友');if(ally)ally.hp=0}
 const field=K.battle(s,{team,mode:'慈悲尖塔',phase:head,sky:s.boss2?'eclipse':'spire',time:false})
 return `<div inert class="tp-freeze">${field}</div><div class="bp-gate tp-story" role="dialog" aria-modal="true">
   <div class="tp-portrait ${portrait}" style="--portrait:url('../../../resources/portraits/${enemy}.png')">${guard}</div>
   <div class="tp-chapter"><span>${crown}第 ${s.floor} 层</span><h1>${head}</h1><p>${e(name)}</p></div>
   ${dialogue(s)}</div>`
}
K.webBlessings=(s,p)=>{
 if(p.side==='敌')return ''
 const i=p.self?own(s):s.squad.indexOf(roster(s)[p.seat])
 return (s.blessed[i]||[]).map(id=>{
   const b=gifts[id]
   return `<article>${art(b,52)}<div><b>${b.name} <i>${b.elite?'精英':'普通'}祝福${b.unique?' · 唯一':''}</i></b><p>${b.desc}</p></div></article>`
 }).join('')
}
function archive(s){
 const list=s.squad.map((p,i)=>{
   if(!p)return ''
   const mine=p.me
   const used=mine&&s.usedGift
   const ids=(s.blessed[i]||[]).filter(id=>s.gifts.includes(id))
   if(!ids.length&&!used)return ''
   return `<section><h3>${face(p.id,44)}${e(who(p))}<b>${mine?'我':p.ai?'AI':e(p.nick)}</b><small>${ids.length} 项</small></h3>
    ${[...ids,...(used?[used]:[])].map(id=>{
      const b=gifts[id]
      return `<div class="tp-gift-row ${id===used?'tp-used':''}">${art(b,41)}
       <strong>${b.name}</strong><p>${id===used?'已消耗':b.desc}</p></div>`
    }).join('')}</section>`
 }).join('')
 return `<div class="tp-shade"><div data-do="close" class="tp-dismiss" aria-hidden="true"></div>
   <section class="tp-book" role="dialog" aria-modal="true" aria-label="已获祝福">
    <header>${icon('book',24)}已获祝福 <b>${s.gifts.length}</b>${btn('close','收起'+icon('close',18),'tp-fold')}</header>
    <div data-scroll="blessings" tabindex="0">${list||'尚未获得祝福'}</div>
    ${s.coop||s.web?`<footer>${icon('clock',16)}战斗仍在进行</footer>`:''}
   </section></div>`
}
function card(id,i){
 const b=gifts[id]
 const title=b.elite?'精英祝福':'普通祝福'
 return `<button data-do="tpGift:${id}" class="tp-card ${b.elite?'tp-elite':''}" style="--order:${i}" aria-label="${title}，${b.unique?'唯一，':''}${b.name}，${b.desc}">
   <span class="tp-frame"><span class="tp-art">${art(b,226)}</span></span>
   <span class="tp-ribbon"><i></i>${title}</span>
   ${b.unique?'<span class="tp-unique">唯一</span>':''}
   <strong><i></i>${b.name}<i></i></strong>
   <span class="tp-effect">${b.desc}</span>
   <span class="tp-select">${icon('check',15)}选取</span>
  </button>`
}
const clock=r=>`<span class="tp-clock">${icon('clock',17)} <b data-tp-time>${r.remaining}</b> 秒后自动选择</span>`
function reward(s){
 const r=s.reward,p=s.squad[own(s)]
 const web=s.web
 return `${web?'<div inert>'+K.battle(s,{team:K.towerTeam(s),mode:'慈悲尖塔',phase:'选择祝福',sky:'spire',time:false})+'</div>':''}
 <div class="tp-reward ${web?'tp-popup':''}" role="dialog" aria-modal="true" aria-label="选择祝福">
    <div class="tp-offer">
      <h1>选择祝福</h1>
      <p>${face(p.id,39)}${e(who(p))} <i></i>第 ${s.floor} 层通关</p>
      <div class="tp-hand">${r.options.map(card).join('')}</div>
      ${s.coop||web?clock(r):btn('tpPause',icon('back',17)+'暂离','tp-fold')}
    </div>
 </div>`
}
function distribution(s){
 const r=s.reward,seat=own(s),me=gifts[r.claimed[seat]],i=waiting(s)
 const title=i<0?'全队领取完毕':s.squad[i].ai?'AI 正在选择':'等待队友选择'
 const rows=s.squad.map((p,j)=>{
  if(!p)return ''
  const picked=gifts[r.claimed[j]]
  const state=picked?r.auto[j]?'超时代选':p.ai?'AI 代选':'已领取':i===j?'选择中':'尚未领取'
  return `<div class="tp-recipient ${picked?'tp-done':''}">${face(p.id,54)}
    <span><small>${p.me?'我':e(p.nick)}</small>${e(who(p))}</span>
    <span>${picked?art(picked,39)+picked.name:icon('clock',19)+'待选祝福'}</span>
    <b>${picked?icon('check',16):''}${state}</b></div>`
 }).join('')
 return `<div class="tp-reward tp-wait" role="status" aria-live="polite">
   <div class="tp-receipt"><div class="tp-earned ${me?.elite?'tp-elite':''}">${art(me,196)}<b>${me.name}</b></div>
   <div class="tp-ledger">
    <div class="tp-stamp">${crown}第 ${s.floor} 层通关</div>
    <h1>${title}</h1>${rows}
    <footer>${i<0?icon('tower',18)+'即将进入第 '+(s.floor+1)+' 层':s.squad[i].ai?icon('users',18)+'队友自动选择中':clock(r)}</footer>
   </div></div>
  </div>`
}
function paper(title,content,actions){
 return `<div class="k-overlay"><section class="bp-paper tp-dialog" role="dialog" aria-modal="true" aria-label="${title}">
  <header>${crown}<h2>${title}</h2></header>${content}
  <nav>${btn('close','取消','tp-cancel')}${actions}</nav>
 </section></div>`
}
const primary=(action,label)=>btn(action,label+icon('next',17),'tp-primary')
function prompt(s){
 const cp=s.checkpoint
 if(s.modal==='tpPause')return paper('暂离尖塔',`<p>第 ${s.floor} 层已通关。下次继续挑战时，将回到当前的祝福选择。</p>`,primary('tpExit','返回组队'))
 if(s.modal==='T04'){
   const input=`<label>房间码<input autofocus data-field="towerCode" placeholder="输入六位房间码" maxlength="6" inputmode="numeric" autocomplete="off" value="${e(s.towerCode)}"></label>`
   const status=s.connecting?`<div class="tp-dial">${icon('refresh',25)}正在${s.connecting==='host'?'创建合作房':'连接房间　'+s.connecting}…</div>`:
    input+`<p class="${s.joinError?'tp-error':''}" role="status">${s.joinError||'普通对战房间将转至联机等待室。'}</p>`
   return paper(s.connecting==='host'?'创建合作房':'加入房间',status,s.connecting?'':primary('towerJoin','加入房间'))
 }
 if(s.modal==='T05'){
   const active=s.offer==='resume'
   const title=active?'继续挑战':'开始新的挑战'
   const faces=cp.squad.filter(Boolean).map(p=>face(p.id,45)).join('')
   const text=active?cp.pending&&!s.web?'上次已通关本层，继续选择未领取的祝福。':'从本层入口继续，保留队伍和已有祝福。':`进入第一层会覆盖第 ${s.saved} 层的单人存档。`
   return paper(title,`<div class="tp-save"><b>第 ${s.saved} 层</b><span>${cp.pending&&!s.web?'祝福待选':'楼层入口'}</span><div>${faces}</div></div>
    <p class="${active?'':'tp-error'}">${text}</p>`,
    btn(active?'tpNew':'tpResume',active?'开始新挑战':'继续挑战','tp-alt')+primary(active?'tpResume':'tpNew',active?'继续挑战':'开始新挑战'))
 }
 if(s.modal==='tpAllies'){
   const labels=Object.values(CAST).filter(c=>!s.squad.some(p=>p?.id===c.id))
   return paper('添加 AI 队友',`<div class="tp-allies" data-scroll="tp-allies">${labels.map(c=>btn('tpAlly:'+c.id,face(c.id,46)+e(c.name))).join('')}</div>`,'')
 }
}
function webTeam(s){
 const {accent,pigment}=K.theme(s)
 const list=roster(s).map(p=>btn('tpRemove:'+s.squad.indexOf(p),face(p.id,54)+e(who(p))+(p.me?'<small>我</small>':icon('close',19)),'bp-pass '+(p.me?'bp-mine':''),p.me)).join('')
 return `${K.selection({...s,id:'T01'},true)}
  <div class="bp-draft tp-web" style="--foam:${accent};--red:${pigment}">
   <header>${btn('towerBack',icon('back')+'返回','bp-quiet')}<span class="bp-cut"><span>慈悲尖塔</span></span><span>组队<b>${roster(s).length} / 3 人</b></span>
   ${s.saved?btn('towerResume',icon('play',16)+'继续挑战','bp-continue'):''}${btn('host:tower',icon('plus')+'联机建房','bp-quiet')}${btn('N01',icon('users')+'加入房间','bp-quiet')}</header>
   <section class="bp-stubs">${list}${roster(s).length<3?btn('tpAllies',icon('plus')+'添加 AI 队友','bp-pass bp-open'):''}
     ${btn('towerBegin',crown+'开始闯关<i></i>','bp-ticket')}</section>
  </div>`
}
function view(s,v){
 const render=VARIANTS[v]
 if(/^T0[1-5]$/.test(s.id)){
   if(s.web&&!s.coop)return webTeam(s)
   if(s.id!=='T01')return render('T01',{...s,id:'T01'},K)
 }
 if(s.id==='T07')return between(s)
 if(s.id==='T08'&&s.web)return render('T08',{...s,gifts:[]},K)
 if(s.id==='T09')return `<div class="bp-gate tp-choice">${dialogue(s)}</div>`
 if(s.id==='T10')return incident(s)
 if(s.id==='T11')return render('T08',{...s,id:'T08'},K)
 if(s.id==='T12')return reward(s)
 if(s.id==='T13')return distribution(s)
}
function connect(s,code){
 if(s.connecting)return
 if(code!=='host'&&!/^\d{6}$/.test(code)){s.joinError='请输入完整的六位房间码。';return}
 s.connecting=code
 K.later(()=>{
  if(s.id!=='T04'||s.connecting!==code)return
  s.connecting=false
  if(code==='host')room(s,true,'168168')
  else if(code==='168168')K.joinTower(s,code)
  else if(K.rooms.some(r=>r.code===code))K.joinRoom(s,code)
  else s.joinError='没有找到这个房间，请核对房间码。'
 },850)
}
function closePanel(s){
 if(s.id==='T04'||s.id==='T05'){
   const {grade,full,pose,gate}=s
   K.go(s.draftId||'T01')
   Object.assign(s,{grade,full,pose,gate})
 }else if(s.id==='T11')K.go('T08')
 else s.modal=''
}
function reading(s){
 if(s.revealed===s.line||s.reduced)return false
 return document.getAnimations().some(a=>a.animationName==='tp-ink'&&a.playState==='running')
}
function handle(s,key,v){
 if(!s.id.startsWith('T'))return
 if(s.modal==='T11'){
   if(key==='close'||key==='T11'){closePanel(s);return true}
   return
 }
 if(s.modal==='tpPause'||s.modal==='tpAllies'){
   if(key==='close')s.modal=''
   else if(key==='tpExit')K.go('T01')
   else if(key==='tpAlly'&&CAST[v]&&roster(s).length<3){
     const i=s.squad.indexOf(null)
     s.squad[i]=K.ai(v,i)
     s.modal=''
   }
   return true
 }
 if(s.id==='T04'||s.id==='T05'){
   if(key==='close')closePanel(s)
   else if(key==='towerJoin')connect(s,s.towerCode.trim())
   else if(key==='tpResume')resume(s)
   else if(key==='tpNew'){
     if(s.offer==='resume')s.offer='overwrite'
     else if(s.web)start(s)
     else K.go('T06')
   }
   return true
 }
 if(/^T0[123]$/.test(s.id)){
   switch(key){
   case 'pick':case 'slot':case 'toggleAI':case 'towerSwap':
     lineup(s,key,v)
     if(s.coop&&!s.host&&key==='pick'){
       notify('角色已选定，等待房主开始')
       K.later(()=>{if(s.id==='T03'&&!s.host)start(s)},3500)
     }
     break
   case 'towerBack':K.go('M02');break
   case 'towerLeave':leave(s);K.go('T01');break
   case 'towerCopy':
     if(navigator.clipboard)navigator.clipboard.writeText(s.roomCode).then(()=>notify('已复制房间码　'+s.roomCode),()=>notify('房间码　'+s.roomCode))
     else notify('房间码　'+s.roomCode)
     break
   case 'towerCreate':case 'T04':
     s.draftId=s.id
     K.go('T04',{towerCode:''})
     if(key==='towerCreate')connect(s,'host')
     break
   case 'towerResume':case 'towerBegin':
     if(s.coop){
       if(s.host&&s.squad[own(s)].id)start(s)
     }else if(s.saved){
       s.draftId=s.id
       K.go('T05',{offer:key==='towerResume'?'resume':'overwrite'})
     }else if(s.web)start(s)
     else K.go('T06')
     break
   case 'tpAllies':s.modal=key;break
   case 'tpRemove':if(s.squad[+v]?.ai)s.squad[+v]=null;break
   default:return
   }
   return true
 }
 if(key==='enterTower'&&(s.id==='T06'||s.id==='T09')){start(s);return true}
 if((key==='advance'||key==='skip')&&['T06','T07','T09','T10'].includes(s.id)){
   if(key==='skip'&&s.id==='T09'){K.go('T06');s.line=K.lines(s).length;return true}
   if(key==='advance'&&reading(s)||s.id==='T09'){s.revealed=s.line;return true}
   if(s.id==='T06')return
   const [lines]=story(s)
   if(!lines||key==='skip'||s.line+1>=lines.length)played(s)
   else s.line++
   return true
 }
 if(s.id==='T08'&&key==='T11'){
   if(!s.modal&&s.gifts.length)s.modal='T11'
   return true
 }
 if(s.id==='T12'||s.id==='T13'){
   if(key==='timeout')timeout(s)
   else if(s.id==='T12'&&key==='tpGift')choose(s,v)
   else if(s.id==='T12'&&key==='tpPause'&&!s.coop&&!s.web)s.modal=key
   return true
 }
 if(s.id==='T14'&&key==='regroup'){
   s.death=!s.won
   K.go('T01')
   return true
 }
}
function back(s){
 if(!s.id.startsWith('T'))return
 if(s.id==='T12'||s.id==='T13'){
   if(!s.coop&&!s.web&&s.id==='T12')s.modal='tpPause'
   return true
 }
 if(s.id==='T07'||s.id==='T10'){played(s);return true}
 if(s.id==='T09'){K.go('T01');return true}
 if(/^T0[1-3]$/.test(s.id)){
   if(s.full)s.full=false
   else if(s.swap>=0)s.swap=-1
   else if(s.coop){leave(s);K.go('T01')}
   else K.go('M02')
   return true
 }
}
function key(s,k){
 if(s.modal||!s.id.startsWith('T'))return
 if(s.id==='T12'&&/^[123]$/.test(k)){K.action('tpGift:'+s.reward.options[+k-1]);return true}
 if(['T06','T07','T09','T10'].includes(s.id)&&['Enter',' '].includes(k)&&document.activeElement===document.body){
   if(s.id==='T09'&&!reading(s))document.querySelector('.tp-answer button')?.focus()
   else K.action(s.id==='T06'&&s.line>=K.lines(s).length?'enterTower':'advance')
   return true
 }
}
function typeLetters(el){
 const walk=document.createTreeWalker(el,NodeFilter.SHOW_TEXT),nodes=[]
 while(walk.nextNode())nodes.push(walk.currentNode)
 let index=0
 for(const node of nodes){
   node.replaceWith(...Array.from(node.data,ch=>{
     if(ch==='\n')return ch
     const span=document.createElement('span')
     span.className='tp-letter'
     span.style.animationDelay=(26*index++)+'ms'
     span.textContent=ch
     return span
   }))
 }
}
let tick
function after(s){
 clearInterval(tick)
 if(!s.id.startsWith('T'))return
 if(s.id==='T04'&&!s.connecting)document.querySelector('[data-field="towerCode"]')?.focus()
 if(['T06','T07','T09','T10'].includes(s.id)&&!s.reduced&&s.revealed!==s.line){
   document.querySelectorAll('[data-do="advance"] .bp-lines,[data-do="advance"] .a-tale').forEach(typeLetters)
 }
 if(!['T12','T13'].includes(s.id))return
 const r=s.reward
 if(s.id==='T12'){
   const cards=[...document.querySelectorAll('.tp-card')]
   if(!s.reduced){
     r.openAt=performance.now()+270
     cards.forEach(b=>b.disabled=true)
     setTimeout(()=>cards.forEach(b=>b.disabled=false),270)
   }
 }
 if(!(s.coop||s.web)||!K.ui.clock||waiting(s)<0)return
 if(r.sample){r.sample=false;waitForTeam(s)}
 tick=setInterval(()=>{
   if(!K.ui.clock||document.hidden||document.querySelector('dialog[open]'))return
   r.remaining--
   document.querySelectorAll('[data-tp-time]').forEach(el=>el.textContent=r.remaining)
   if(r.remaining<=0)K.action('timeout')
 },1000)
}
modules.push({init,enter,view,handle,back,key,after,modal(s){return s.modal==='T11'?archive(s):prompt(s)}})
})()
