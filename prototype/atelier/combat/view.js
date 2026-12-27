'use strict'
;(()=>{
const {e,icon,art,face,actor}=K
const button=(act,body,css='',disabled=false,label='')=>`<button class="${css}" data-do="${act}" ${disabled?'disabled':''} ${label?'aria-label="'+e(label)+'"':''}>${body}</button>`
const modes=['手动','自动出拳','半自动','全自动']
const hands=['石头','剪刀','布','手心','手背'], colors=['#df442a','#2855b6','#128580','#d46b1d','#6242b4']
const decisions={
 D01:['hashirama',2,'招架','回合结束'], D02:['izuna',3,'宇智波的荣耀','准备阶段'],
 D03:['shisui',3,'别天神 · 夺舍','击败对手'], D04:['shisui_new',1,'幻影瞬身','即将受击'],
 D05:['shisui_new',3,'别天神 · 回溯','准备阶段'], D06:['oberon',1,'夜之帷幕','准备阶段'],
 D07:['minato',1,'飞雷神 · 迎击','即将受击'], D08:['minato',4,'螺旋丸反击','闪避成功'],
 D09:['emiya',1,'投影','准备阶段'], D10:['shisui_new',2,'日影舞','四段分配'],
 D11:['shisui',1,'日晕舞','选择衔接'], D12:['oberon',2,'梦之终结','回合结束'],
 D13:['caster',4,'湖之加护','回合结束']
}
const own=id=>/^[AB]\d\d$/.test(id)||!!decisions[id]
const battle=id=>own(id)||id==='T08'
const online=s=>s.mode==='net'||s.mode==='tower'&&s.coop
const palm=id=>id==='A01'
const requesting=id=>['A01','A02','A05'].includes(id)
const aiming=id=>['A09','A10','A11'].includes(id)
const mine=f=>f.team.find(p=>p.self)
const enemy=(p,q)=>p!==q&&(!p.clan||p.clan!==q.clan)
const reach=(i,j,n)=>Math.min(Math.abs(i-j),n-Math.abs(i-j))
const distance=(f,p)=>reach(f.team.indexOf(mine(f)),f.team.indexOf(p),f.team.length)
const stamp=(s,text,event)=>s.fight.records.push([s.round,text,event])
const players=team=>team.map(p=>({id:p.seat,hero:p.id,label:p.name,caption:(p.seat+1)+' 号 · '+p.name}))
const message=text=>{const epoch=K.s.epoch;requestAnimationFrame(()=>{if(K.s.epoch===epoch)K.toast(text)})}
function duration(s,id){
 const n=id==='A05'?1:['D09','D10','D14'].includes(id)?4:decisions[id]?3:aiming(id)||id==='A07'?2:0
 return online(s)||decisions[id]||id==='D14'?(s.times||K.times)[n]:s.clock??60
}
function roster(s){
 if(s.mode==='tower')return K.towerTeam(s).map((p,i)=>({...p,seat:i,clan:p.side==='敌'?2:1}))
 return K.party(s).map((id,i)=>{
   const c=CAST[id],clan=s.mode==='net'&&s.kind==='2v2'?(i<2?1:2):0
   const self=i===(s.mode==='net'?s.meSeat??0:0)
   return {id,seat:i,self,clan,side:clan?((self?'我·':'')+(clan===1?'甲':'乙')):'',name:c.name,max:c.hp,hp:c.hp,qi:id==='caster'?5:0,marks:id==='minato'?3:0}
 })
}
function base(s){
 const team=roster(s)
 return {team,players:players(team),phase:team.length>=5?'A01':'A02',participants:team.map((_,i)=>i),winners:[],picks:[],report:-1,inspect:0,skill:0,target:-1,control:0,history:[],records:[],used:[],copies:[],speed:s.animation||1,turn:0}
}
function seed(s,id,direct){
 if(id==='D14'){
   if(!s.fight)s.round=7
   s.seconds=duration(s,id)
   return
 }
 if(!battle(id))return
 const d=decisions[id],preset=direct&&!['B01','B02','A01','A02','T08'].includes(id)
 if(direct){
   if(['B03','B04','A01','A09'].includes(id))s.count=8
   if(id==='B10'||id==='D05')s.count=3
   if(id==='A11')s.count=2
   if(d)s.char=d[0]
   if(id==='A10'||id==='B11')s.char='hashirama'
   if(id==='B04')s.char='minato'
   if(id==='B03')s.group=['mightgai','emiya','sasuke','oberon','minato','caster','shisui_new','emiya']
 }
 s.round=preset?id==='A11'?12:7:1
 const f=s.fight=base(s),self=mine(f),team=f.team
 f.startN=team.length
 f.phase=id==='B10'||id==='B11'?id:id==='A08'?'A07':id[0]==='B'||id==='T08'?f.phase:id
 f.owner=team.indexOf(self)
 if(preset){
   team.forEach((p,i)=>{p.qi=[5,2,1,4,2,3,0,1][i];p.hp=Math.min(p.max,[10,4,2,5,3,5,4,2][i])})
   if(self.id==='mightgai')self.gates=5
   if(self.id==='hashirama')self.bells=2
   if(self.id==='shisui_new')self.ghosts=3
   if(d)self.qi=id==='D10'?1:id==='D09'?6:3
   if(id==='D03')team[1].hp=0
   if(id==='D10')self.ghosts=0
   if(id==='D07')team.forEach((p,i)=>p.marked=[1,3,5].includes(i))
   if(id==='D11')f.target=1
   if(id==='D12')self.curtain=true
   if(id==='D05'){f.startN=4;f.previous=[...team.map(p=>({...p,hp:p.max})),{id:'sakura',name:'春野樱',hp:3,max:8,qi:1,seat:3}]}
   if(id==='B03')team[1].hp=1
   if(id==='B04')team.forEach((p,i)=>p.status=[['盾 2','免疫 1'],['门 5','分身 1'],['延迟 3','麻痹 1','盾 2','标记','燃烧 2'],['钟 2'],['击飞 1'],['托管'],['燃烧 2'],['标记','解']][i])
   if(id==='B06')f.inspect=1
   if(id==='A08')f.inspectSkill=2
   if(id==='A05')f.participants=[0,2]
   if(id==='A03'||id==='A04'){f.question='A02';f.pick=0;f.roll=[0,1,0,1];f.winners=[0,2];f.next='A05'}
   if(id==='A06')f.owner=1
   if(id==='A10')f.skill=4
   if(id==='A11'){self.gates=8;self.qi=2;f.skill=4;f.target=1;f.startN=4}
   if(id==='B11'){f.effect={name:'木龙覆花海',art:CAST.hashirama.skills[4].art,summary:'全场命中 · 禁锢 3 回合',hits:{1:'−2',2:'−2',3:'−2'}};team[2].hp=0}
   if(id==='B10'){f.startN=4;f.effect={summary:'卡斯特已离场 · 站位重排',hits:{}}}
   for(let i=1;i<=6;i++){
     const p=team[i%team.length],q=team[(i+1)%team.length]
     f.records.push([i,p.name+' 赢得猜拳，获得行动权。',{source:p.seat,kind:'win',move:'猜拳',result:'行动权'}],
       i%2?[i,p.name+' 聚气，获得 1 气。',{source:p.seat,kind:'charge',move:'聚气',result:'+1 气'}]:
         [i,p.name+' 对 '+q.name+' 使用普攻，造成 1 点伤害。',{source:p.seat,target:q.seat,kind:'hit',move:'普攻',result:'−1'}])
   }
   if(['B06','B07','B08','B09','A08'].includes(id))s.modal=id
 }
 s.seconds=duration(s,f.phase)
}
function phase(s,id,fields={},preserveTime=false){
 const f=s.fight
 Object.assign(f,{phase:id,sub:-1,notice:''},fields)
 if(id==='D13')f.owner=f.team.indexOf(mine(f))
 if(!preserveTime)s.seconds=duration(s,id)
 if(s.id==='D14'&&s.mode==='tower')K.go('T08',{resumeForge:true})
 else if(s.id!=='T08')K.go(id)
 else s.modal=''
}
function initialize(s,id){seed(s,id,true)}
function enter(s,id){
 if(id==='T08'&&s.resumeForge){s.resumeForge=false;return}
 if(['T08','B01','D14'].includes(id))seed(s,id,false)
 else if(own(id)&&s.fight?.phase!==id)seed(s,id,true)
}
function handImage(index,size){
 const back=index>2, part=back?index-3:index
 return `<i class="cf-hand${back?' duel-pick':''}" style="--hand-size:${size}px;background-image:url('${K.src}${back?'interface/duelist_hands':'gesture_icons'}.png');background-size:${back?200:300}% 100%;background-position:${part*(back?100:50)}% 0"></i>`
}
function gestureBar(f){
 const two=palm(f.phase)
 return `<section class="cf-hands">${(two?[3,4]:[0,1,2]).map((h,i)=>button('cfHand:'+i,
 `<span class="cf-color" style="--suit:${colors[h]}"></span>${handImage(h,two?76:h===0?90:78)}<b><i>${i+1}</i>${hands[h]}</b>`,'cf-orb hand'+h,false,hands[h])).join('')}
 <p>${two?'人数少的一方晋级，平分或全同则重选':'石头克剪刀　·　剪刀克布　·　布克石头'}</p></section>`
}
function resources(p){
 const status=(p.status||[]).slice()
 if(p.bells)status.push('钟 '+p.bells)
 if(p.ghosts)status.push('幻影 '+p.ghosts)
 if(p.gates)status.push('门 '+p.gates)
 if(p.copies)status.push('分身 '+p.copies)
 if(p.marked)status.push('标记')
 if(p.curtain)status.push('夜幕')
 if(p.double)status.push('翻倍')
 if(p.push)status.push('击飞')
 if(p.parry)status.push('招架')
 if(p.shield)status.push('盾 '+p.shield)
 return status
}
const statuses={
  标记:[0,'飞雷神标记','施术者可移除标记以换位或闪避。你可以花一次行动拔除标记。'],
  解:[1,'解','施加者与目标的距离缩短，造成的伤害增加 1。'],
  盾:[2,'护盾','优先吸收伤害，耗尽后消失。'],招架:[3,'招架','首次受击减伤并反击，免疫同次攻击附带的控制。'],
  麻痹:[4,'麻痹','跳过出拳，不能招架或使用飞雷神迎击。'],延迟:[5,'延迟伤害','下回合结束时结算。'],
  击飞:[6,'击飞','仍可出拳，赢得行动后只能聚气。'],禁锢:[7,'禁锢','麻痹并失去技能。'],
  禁技:[7,'封技','不能施放主动技能，仍可普攻或聚气。'],
  免疫:[28,'免伤','抵消下一次攻击造成的伤害。'],分身:[9,'分身','每个分身抵挡一次伤害，聚气时额外获得 1 气。'],
  燃烧:[10,'燃烧','回合末失去生命，燃烧本身不会致死。'],夜幕:[11,'夜幕','本回合伤害归零，回合结束时可让一人下次伤害翻倍。'],
  钟:[12,'钟','可消耗 1 钟发动招架或砸钟。'],门:[13,'八门遁甲','聚气时开门。第八门改变形态，解锁夜凯与夕象。'],
  幻影:[14,'幻影','每个幻影使普攻伤害增加 0.5，可消耗幻影闪避或施放日影舞。'],翻倍:[15,'伤害翻倍','下一次造成的伤害翻倍。'],
  托管:[-1,'AI 托管','由 AI 代为行动，重连后可以接管。'],夺舍:[1,'夺舍','接管目标角色，阵亡时恢复至夺舍前的状态。'],
  苦无:[0,'苦无余量','飞雷神消耗 1 枚苦无来标记目标，飞雷神聚消耗一次行动补充 1 枚。']
}
function badge(text,i){
 const {name,label,svg,count}=K.mofengItem(text,0,statuses)
 return button('cfBadge:'+i+':'+name,svg+(count?'<b>'+count+'</b>':''),'cf-token token-'+statuses[name][0],false,label+(count?' '+count:''))
}
function personal(s,f){
 const p=mine(f),idx=f.team.indexOf(p),mode=f.away?'接管':modes[f.control],stock=p.marks||0
 const title=p.gates===8?'八门全开':CAST[p.id]?.full.match(/（(.+)）/)?.[1]||CAST[p.id]?.role.split(' / ')[0]
 const resource=p.id==='minato'?button('cfBadge:'+idx+':苦无','苦无<b>'+stock+'</b>','cf-stock stock'+(stock?'':' spent')+(stock>99?' compact':''),false,'苦无余量 '+stock+' 枚'):
   s.web?'':e(resources(p)[0]||'')
 return `<aside class="cf-me mf-ticket hud">
 ${button('unit:'+idx,face(p.gates===8?'mightgai_gate':p.id,93),'cf-self portrait-face',false,'查看'+p.name)}<i class="halo"></i>
 <strong>${e(p.name)}</strong><small>${e(title)}</small><div class="health">${InkHealth.meter(p.hp,p.max)}</div>
 <b class="qi${p.qi>=100?' compact':''}">${p.qi}</b><span class="resource">${resource}</span>
 ${button('B07',mode+icon('repeat',15),'cf-mode control-mode'+(mode.length>2?' long':''))}</aside>`
}
function handResult(f){
 if(!f.winners.length)return palm(f.question)?'人数相同或全同 · 重新选择':'平局 · 重新出拳'
 const list=f.winners.map(i=>f.team[i].name)
 return list.join('、')+(list.length===1?' 获得行动权':palm(f.question)?' 晋级猜拳':' 进入加赛')
}
function phaseTitle(f,spec){
 const id=f.phase
 if(spec)return '观战中'
 if(decisions[id])return decisions[id][2]+' · '+(id==='D09'?(f.sub>=0?'选择技能':'选择角色'):id==='D10'?'第 '+(f.picks.length+1)+' 段':decisions[id][3])
 if(requesting(id)&&!f.participants.includes(f.team.indexOf(mine(f))))return id==='A05'?'加赛进行中':'等待其他玩家出拳'
 if(requesting(id)&&f.control)return '自动出拳中'
 return ({A01:'手心手背 · 请选择',A02:'选择你的手势',A03:'等待其他玩家',A04:f.winners.length===0?'平局':palm(f.question)?'黑白配揭晓':'猜拳揭晓',A05:'加赛 · 请出拳',
 A06:f.owner===f.team.indexOf(mine(f))?'准备阶段':'等待 '+f.team[f.owner]?.name+' 行动',A07:mine(f).curtain?'夜幕中 · 伤害归零':mine(f).gates===7?'开八门 · 回复后持续燃烧':'轮到你行动',
 A09:'选择目标',A10:'全体范围',A11:'确认释放',B10:'战局变化',B11:f.effect?.name||'行动结算'})[id]
}
function mark(f,i){
 const p=f.team[i],id=f.phase,participant=f.participants.includes(i)
 const role=i===f.owner,extra=[],styles=[]
 const buff=resources(p)
 if(id==='A04'&&participant){
   const h=f.roll[i]+(palm(f.question)?3:0),win=f.winners.includes(i)
   extra.push(`<span class="cf-reveal ${win?'cf-win':''}">${handImage(h,37)}<b>${win?f.winners.length===1?'胜出':'晋级':hands[h]}</b></span>`)
   if(win)styles.push('cf-light')
 }else if(id==='A03'&&participant){
   extra.push(`<span class="cf-badge">${p.self||i%2===0?icon('check',14)+'已选':'思考中'}</span>`)
 }else if(id==='A05'){
   if(participant){extra.push('<span class="cf-badge">加赛</span>');styles.push('cf-light')}
   else styles.push('cf-waiting')
 }else if(aiming(id)){
   const k=skills(f)[f.skill],issue=targetIssue(f,p,k),area=id==='A10'||!needsTarget(k)
   const active=area?affected(f,k).includes(i):!issue
   if(active)styles.push('cf-aimable')
   if(i===f.target)styles.push('cf-chosen')
   const title=area?(active?'命中':''):p.self&&issue?'':i===f.target?'目标':issue?'距离 '+distance(f,p):'可选'
   if(title)extra.push(`<span class="cf-badge ${!active?'cf-dim':''}">${title}</span>`)
 }else if(['A06','A07','B11'].includes(id)&&role||decisions[id]&&p.self){
   styles.push('cf-light')
   extra.push(`<span class="cf-badge">${decisions[id]?'决策':'行动'}</span>`)
 }else if(buff.includes('托管')){
   extra.push(button('cfBadge:'+i+':托管','托管','cf-badge mf-managed',false,p.name+' · AI 托管'))
 }
 const seals=buff.filter(t=>t!=='托管')
 if(seals.length)extra.push(K.mofengRail(p,i,f.team.length,seals.map((text,j)=>K.mofengItem(text,j,statuses))))
 const hit=id==='B11'&&f.effect?.hits?.[i]
 if(hit){
   extra.push(`<em class="cf-hit ${String(hit).includes('+')?'cf-gain':''}">${e(hit)}</em>`)
   styles.push('cf-struck')
 }
 if(!p.hp)styles.push('cf-out')
 const side=f.team.filter(q=>q.id===p.id).length>1?(p.side||(p.self?'我':''))+(p.seat+1)+'号':p.side
 return {...p,side,id:p.gates===8?'mightgai_gate':p.id,pose:hit?5:id==='B11'&&role?2:0,css:styles.join(' '),extra:extra.join('')}
}
function field(s,{spectate=false}={}){
 const f=s.fight||base(s),id=f.phase,decision=decisions[id]&&!spectate
 const mode=s.mode==='tower'?'慈悲尖塔':s.mode==='net'?(s.kind==='2v2'?'联机 2 对 2':'联机混战'):'经典对战'
 const sky=s.mode==='tower'?(s.boss2?'eclipse':'spire'):s.sky||((f.startN||4)>f.team.length?(f.team.length<=2?'night':f.team.length<=3?'dusk':'day'):'day')
 const team=spectate?f.team.filter(p=>!p.self&&p.hp>0).map(p=>({...p,self:false,action:'unit:'+f.team.indexOf(p)})):f.team.map((p,i)=>mark(f,i))
 const tools=button('speed',(f.speed||1)+'×','',false,'演出速度')+button('B08',icon('book'),'',false,'战报')+button('B09',icon('menu'),'',false,'对战菜单')
 const time=spectate||id==='A04'||id==='B11'||id==='B10'?false:s.seconds||'不限时'
 const extra=decision||spectate?'':personal(s,f)+commandBar(s,f)+pointer(f)+cutin(s,f)
 const html=K.battle(s,{team,mode,sky,tools,time,phase:phaseTitle(f,spectate),extra})
 return `<div class="cf ${decision?'cf-decision':''} cf-${id} cf-count${team.length}" style="--cf-speed:${f.speed}">${decision?'<div inert>'+html+'</div>'+decisionPanel(s,f):html}</div>`
}
K.combatField=field
function cutin(s,f){
 const a=f.effect,p=f.team[f.owner]
 if(s.reduced||f.phase!=='B11'||!a?.art||!CAST[p?.id]||!a.name)return ''
 return `<div class="cf-flash" aria-hidden="true">${art(a.art,174)}<strong>${e(a.name)}</strong>${K.hero(p.gates===8?'mightgai_gate':p.id,135,174)}</div>`
}
const gateSkills=[
 {name:'夜凯',short:'夜凯',desc:'造成 5 点伤害。可用生命补足气。若有分身，自动变为双龙戏珠。',art:['mightgai',4,3,3],cost:5,reach:'1',limited:true,pay:true},
 {name:'夕象',short:'夕象',desc:'无视距离造成 1 点伤害。连续行动时伤害递增，可用生命补足气。',art:['mightgai',5,3,3],cost:1,reach:'全场',pay:true},
 {name:'双龙戏珠',short:'双龙戏珠',desc:'与分身共同造成 10 点真实伤害，消耗分身。与夜凯共用限定次数。',art:['mightgai',6,3,3],cost:5,reach:'1',limited:true,pay:true}
]
function skills(f,p=mine(f)){
 const list=(CAST[p.id]?.skills||[]).slice()
 if(p.gates===8)list.push(gateSkills[p.copies?2:0],gateSkills[1])
 if(p.self&&p.id==='emiya')list.push(...f.copies)
 if(p.id==='edohashirama'&&p.qi>=4){
   list[2]={...list[2],name:'仙法·花树界降临',short:'花树界降临',desc:'主目标受到 2 点伤害。相邻其他玩家受到 1 点伤害，均禁锢 2 回合。',art:['awakening',7,4,4]}
   list[3]={...list[3],name:'木龙之术',short:'木龙之术',desc:'范围 2 内其他玩家（含队友）受到 3 点伤害，禁锢者额外受到 2 点。',art:['awakening',8,4,4],reach:'1–2'}
 }
 return list
}
const group=k=>['木龙覆花海','仙法·真数千手','木龙之术','漂泊九尾'].includes(k.short)
const needsTarget=k=>!group(k)&&!['日影舞','影分身','恢复','治疗','飞雷神聚','飞雷神拔除','招架','无限剑制','仲夏夜之梦'].includes(k.short)
const confirmSkill=(p,k)=>k.limited||k.cost>=4||k.pay&&p.qi<k.cost||['无限剑制','圣剑锻造','日影舞'].includes(k.name)
const kind=k=>k.passive?'被动':group(k)?'群体':!needsTarget(k)?k.short==='日影舞'?'四段':'自身':k.reach==='全场'?'全场':'射程 '+k.reach
const amount=(p,k)=>k.pay?Math.max(0,k.cost-p.qi):0
const resourceCost=k=>['砸钟','招架'].includes(k.short)?'1 钟':k.short==='飞雷神'?'1 苦无':k.short==='日影舞'?'3 气 + 3 幻影':k.cost+' 气'
const payment=(p,k)=>amount(p,k)?p.qi+' 气 + '+amount(p,k)+' 生命':resourceCost(k)
function targetIssue(f,q,k){
 const p=mine(f)
 if(q.hp<=0)return '目标已离场'
 if(k.short==='圣盾加护')return ''
 if(k.short==='圣剑锻造')return p===q?'请选择其他玩家':''
 if(!enemy(p,q)&&!group(k))return p===q?'请选择对手，不能选自己':'请选择对手，不能选队友'
 const range=k.reach==='全场'||k.short==='漂泊九尾'?99:+String(k.reach).split('–').at(-1)
 if(distance(f,q)>range)return '超出射程 · 距离 '+distance(f,q)+' 格'
 return ''
}
function issue(f,k){
 const p=mine(f)
 if(p.push)return '击飞中，只能聚气'
 if(k.passive)return '被动技能'
 if(k.limited&&f.used.includes(k.pay?'夜凯':k.name))return '本局已使用'
 if(['砸钟','招架'].includes(k.name)&&!p.bells)return '钟不足'
 if(k.name==='飞雷神'&&!p.marks)return '标记不足'
 if(k.name==='日影舞'&&(p.ghosts||0)<3)return '还差 '+(3-(p.ghosts||0))+' 幻影'
 if(k.name==='仲夏夜之梦'&&!p.curtain)return '需要夜幕降临'
 if(k.name==='梦之终结')return '回合结束时发动'
 if(k.name==='分身'&&p.copies)return '已有分身'
 if(k.pay&&p.hp<=amount(p,k))return '支付后须保留至少 1 点生命'
 if(!k.pay&&k.cost>p.qi)return '还差 '+(k.cost-p.qi)+' 气'
 if(needsTarget(k)&&!f.team.some(q=>!targetIssue(f,q,k)))return '范围内无目标'
 return ''
}
function affected(f,k){
 return f.team.flatMap((p,i)=>(group(k)?p!==mine(f)&&!targetIssue(f,p,k):k.short==='日影舞'?enemy(mine(f),p):p.self)?[i]:[])
}
function cardBar(f){
 const p=mine(f),choices=skills(f,p)
 const usable=choices.flatMap((k,i)=>['投影','梦之终结'].includes(k.name)||k.name==='飞雷神拔除'&&!p.marked||k.name==='圣剑锻造'&&!p.unlocked||k.name==='八门遁甲'&&p.gates===8?[]:[i])
 const cards=usable.map(i=>{
   const k=choices[i],why=issue(f,k),cost=k.passive?'被动':payment(p,k)
   return `<div class="cf-card ${why?'cf-locked':''}">${button('cfSkill:'+i,`${art(k.art,61)}<small>${e(k.source?'投影 · '+k.source:k.limited?'限定':kind(k))}</small><b>${e(k.short)}</b><em>${e(why&&!k.passive?why.replace('本局已使用','已使用'):cost)}</em>`,'cf-cast',!!why,k.short+' · '+(why||cost))}
    ${button('cfInfo:'+i,icon('book',15),'cf-info',false,'查看'+k.short+'详情')}</div>`
 }).join('')
 const charge=p.gates===7?'开启八门':'聚气'
 return `<section class="cf-cards" style="--cards:${Math.max(4,usable.length)}">
 ${p.push?'<strong class="cf-knock">击飞中，只能聚气</strong>':cards}
 ${button('cfCharge',`${art(CAST[p.id].charge,64)}<b>${charge}</b><em>${icon('bolt',14)} +${1+(p.copies||0)} 气</em>`,'cf-cast cf-charge',false,charge)}</section>`
}
function aimBar(s,f){
 const p=mine(f),k=skills(f)[f.skill],confirm=f.phase!=='A09'
 const target=f.team[f.target],cost=payment(p,k)
 const label=target?seatLabel(f.team,target):!confirm?'点选高亮角色':group(k)?'其他角色 · 含队友':k.name==='日影舞'?'分配四段目标':'自身'
 const description=confirm?(amount(p,k)?'剩余 '+(p.hp-amount(p,k))+' 生命 · ':'')+(k.limited?'限定技 · 每局一次':kind(k)+' · '+k.desc):kind(k)+' · '+k.desc
 return `<aside class="cf-aim" ${confirm?'role="dialog" aria-label="确认释放"':''}>${art(k.art,70)}
 <div><header><strong>${e(k.short)}</strong>${icon('arrow',19)}<b>${label}</b> <em>${cost}</em></header>
 <p>${e(description)}</p></div>
 ${button('cfCancel',icon('back',17)+' 取消','cf-quiet')}
 ${confirm?button('cfConfirm','确认释放','cf-accent'):''}</aside>`
}
function pointer(f,hover=-1){
 if(!aiming(f.phase)||!needsTarget(skills(f)[f.skill]))return ''
 const seats=K.seats[f.team.length],origin=seats[f.team.indexOf(mine(f))]
 const dest=hover>=0?hover:f.target>=0?f.target:f.team.findIndex(q=>!targetIssue(f,q,skills(f)[f.skill]))
 if(!seats[dest]||seats[dest]===origin)return ''
 const x=origin[0]*960,y=origin[1]*540-7,a=seats[dest][0]*960,b=seats[dest][1]*540-7
 const angle=Math.atan2(b-y,a-x)
 return `<svg class="cf-pointer" viewBox="0 0 960 540" aria-hidden="true"><g transform="translate(${x},${y}) rotate(${angle*180/Math.PI})">
 <path d="M28,0H${Math.hypot(b-y,a-x)-40}" stroke="#201e3c" stroke-width="5" opacity=".75"/>
 <path d="M28,0H${Math.hypot(b-y,a-x)-40}" stroke="#ffdf78" stroke-width="3" stroke-dasharray="9 5"/>
 <path d="M-13,-7 L0,0 L-13,7 Z" transform="translate(${Math.hypot(b-y,a-x)-30} 0)" fill="#ffe592" stroke="#422619"/></g></svg>`
}
function commandBar(s,f){
 const id=f.phase,p=mine(f),participates=f.participants.includes(f.team.indexOf(p))
 if(requesting(id)&&participates&&!f.control)return gestureBar(f)
 if(id==='A07'&&f.control<2)return cardBar(f)
 if(aiming(id))return s.web&&id==='A11'?'':aimBar(s,f)
 let primary='',secondary='',advance=''
 if(requesting(id)||id==='A03'){
   primary=!participates?'等待晋级者出拳':f.control?'自动出拳中':'已提交 · 等待揭晓'
   secondary=!participates?'本次无需出拳':id==='A03'?'所有人提交后才会揭晓手势':'可随时切回手动'
   advance='揭晓手势'
 }else if(id==='A04'){
   primary=handResult(f)
   secondary=f.winners.length===1?'本轮行动者已确定':f.winners.length?'只有晋级者继续出拳':'本轮不计胜负'
   advance=({A01:'重新选择',A02:'继续猜拳',A05:'进入加赛',A06:'进入准备'})[f.next]
 }else if(id==='A06'){
   primary=f.notice||phaseTitle(f)
   secondary=f.owner===f.team.indexOf(p)?p.name+' 获得行动权':'对手正在选择行动'
   advance='继续'
 }else if(id==='B11'||id==='B10'){
   const a=f.effect||{}
   primary=a.summary||'行动已结算'
   secondary=f.notice||a.note||'本回合行动结束'
   advance=nextText(s,f)
 }else if(id==='A07'){primary='自动行动中';secondary='可在左下角接管';advance='继续'}
 return `<aside class="cf-wait">${f.effect?.art&&id==='B11'?art(f.effect.art,59):''}<div><strong>${e(primary)}</strong><p>${e(secondary)}</p></div>${button('cfNext:'+id,advance+icon('next',17),'cf-accent')}</aside>`
}

function binary(f,p,q){
 const {phase:id}=f
 return ({
   D01:['首次受击时，该段伤害减半，获得 1 气并反击 1 伤。免疫同次攻击的控制，纯控制不触发。','消耗 1 钟　·　'+p.bells+' → '+(p.bells-1)+' 钟','招架','跳过'],
   D02:['夺取'+q.name+'的行动权。对方本回合失去全部技能，并受到 2 点伤害。','不耗气　·　再次解锁需累计聚气 4 点','释放荣耀','保留荣耀'],
   D03:['接管'+q.name+'的能力，继承其气和一半最大生命。再次阵亡时，恢复夺舍前状态。','限定一次　·　获得 '+q.max/2+' 生命与 '+q.qi+' 气','接管','放弃'],
   D04:[q.name+' 正在攻击你。消耗 1 气和 1 幻影，闪避这次攻击。','剩余 '+p.qi+' 气　·　'+(p.ghosts||0)+' 幻影','瞬身闪避','承受伤害'],
   D05:['撤销上一回合，全员恢复至该回合开始前的状态。离场者回归原位，已消耗的保命祝福一并恢复。','恢复后消耗 1 气','发动回溯','跳过'],
   D06:['现在获得 1 气，本回合造成的伤害归零。回合结束时，让一人下次造成的伤害翻倍。','当前 '+p.qi+' 气　·　开启后 '+(p.qi+1)+' 气','开启夜幕','保持进攻'],
   D08:['已闪避'+q.name+'的攻击。现在可以向对方释放螺旋丸，造成 3 点伤害。','消耗 2 气　·　'+p.qi+' → '+(p.qi-2)+' 气','反击','放弃反击']
 })[id]
}
function projection(f,p){
 if(!p||f.empty)return []
 return (CAST[p.id]?.skills||[]).filter(k=>!k.passive&&!['投影','梦之终结','仲夏夜之梦','圣剑锻造'].includes(k.name))
}
function projectionIssue(f,k){
 if(skills(f).some(b=>b.name===k.name))return '已持有同名技能'
 if(['招架','砸钟'].includes(k.name))return '需要 1 钟'
 if(k.name==='飞雷神')return '需要 1 标记'
 if(k.name==='飞雷神拔除'&&!mine(f).marked)return '没有可拔除的标记'
 if(k.name==='日影舞')return '需要 3 幻影'
 return ''
}
function decisionPanel(s,f){
 const id=f.phase,p=mine(f),q=f.team[f.opponent??1],d=decisions[id],k=CAST[d[0]].skills[d[1]]
 const head=`<div class="cf-dec-portrait">${K.hero(p.id,119,153)}<strong>${e(p.name)} · 我</strong></div>`
 const pick=(act,html,css='',disabled=false)=>button('cfDecision:'+id+':'+act,html,css,disabled)
 const option=(who,i,verb)=>!who.hp?'':pick('target:'+i,`${CAST[who.id]?face(who.id,56):actor(who.id,56)}<b>${e(who.name)}</b><small>${who.hp} / ${who.max}</small><em>${who.self?'自己':seatLabel(f.team,who)!==who.name?(who.seat+1)+'号':verb}</em>`,'cf-person')
 const single=binary(f,p,q),target=f.team[f.target]||q
 let body='',layout=''
 const intro=(title,text,actions='')=>`<div class="cf-dec-intro"><header>${art(k.art,37)}<strong>${title}</strong></header><p>${text}</p>${actions}</div>`
 if(single){
   layout='cf-binary'
   body=`<div class="cf-large-art">${art(k.art,102)}</div><div class="cf-choice"><strong>${d[2]}</strong><p>${single[0]}</p><b>${single[1]}</b></div>
   <div class="cf-verdict">${pick('yes',single[2]+icon('arrow',18),'cf-accent')}${pick('no',single[3],'cf-quiet')}</div>`
 }else if(id==='D07'){
   const dodge=q.marked
   body=intro('飞雷神迎击',q.name+'攻击你。点选标记者换位，由对方承受这次攻击。<br>消耗对应标记，现有 '+p.qi+' 气。')+
    `<div class="cf-options">${f.team.map((who,i)=>who!==q&&who.marked?option(who,i,'换位'):'').join('')}</div>
    <div class="cf-verdict">${dodge?pick('dodge','移除标记 · 闪避','cf-accent'):''}${pick('no','跳过迎击','cf-quiet')}</div>`
 }else if(id==='D09'){
   const cards=i=>projection(f,f.team[i]).map((sk,j)=>{
     const why=projectionIssue(f,sk),who=f.team[i]
     return pick('copy:'+i+':'+j,`${art(sk.art,s.web?38:45)}<span><strong>${e(sk.short)}</strong><b>${e(s.web?who.name:kind(sk))} · ${why||resourceCost(sk)}</b></span>`,'cf-copy',!!why)
   }).join('')
   const source=f.team[f.sub],second=!!source||s.web
   body=intro(source?'投影 · '+source.name:'投影',second?'复制支付 1 气。<br>施放时另付原费用。':'复制支付 1 气。<br>可跨回合保留，使用后消失。',source?pick('back',icon('back',16)+' 返回选人','cf-quiet'):pick('no','跳过投影','cf-quiet'))
   const list=f.team.map((who,i)=>who===p?'':s.web?cards(i):option(who,i,'选技能')).join('')
   body+=`<div class="cf-options ${second?'cf-copy-list':''} ${s.web?'cf-copy-web':''}">${(source?cards(f.sub):list)||'<p>对方暂无可投影技能</p>'}</div>`
 }else if(id==='D10'){
   layout='cf-dance'
   const chosen=f.picks,repeat=chosen.at(-1)>=0
   const steps=Array.from({length:4},(_,i)=>`<i class="${chosen.length===i?'current':''}">${chosen[i]===-1?'跳':chosen[i]>=0?face(f.team[chosen[i]].id,28):i+1}</i>`).join('')
   body=`<div class="cf-steps"><strong>${art(k.art,33)} 日影舞 <small>每段 2 伤 · 可重复</small></strong>
    <div class="cf-track">${steps}${pick('undo',icon('back',16)+' 撤回','cf-quiet',!chosen.length)}</div>
    <div>${pick('skip','跳过本段','cf-quiet')}${pick('fill','剩余段同一人','cf-accent',!repeat)}</div></div>
    <div class="cf-options">${f.team.map((who,i)=>enemy(p,who)?option(who,i,'选择'):'').join('')}</div>`
 }else if(id==='D11'){
   body=intro('日晕舞',target.name+' · 剩余 '+target.hp+' 血<br>每段 1 伤，追击需另付 2 气。<br>当前 '+p.qi+' 气。')+
   `<div class="cf-options">${[0,1,2].map(j=>pick('chain:'+j,`${art(j?['awakening',12,4,4]:k.art,48)}<strong>${j?j+' 段后中断':'打满 3 段'}</strong><span>${j?p.qi>=2?'接九十九 · 2 气':'气不足 · 无追击':'不追击 · 不耗气'}</span>`,'cf-chain')).join('')}</div>`
 }else{
   const dream=id==='D12'
   body=intro(d[2],dream?'一人下次造成的伤害翻倍。<br>可以选择自己。':'一人立即获得 1 气。<br>可以选择自己。')+
   `<div class="cf-options">${f.team.map((who,i)=>option(who,i,dream?'翻倍':who.qi+' → '+(who.qi+1)+' 气')).join('')}</div>`
 }
 return `<section class="cf-deck ${layout}" role="dialog" aria-modal="true" aria-label="${d[2]}">${head}${body}</section>`
}
function overlay(s){
 if(!['B06','B07','B08','B09','A08','A11','cfBadge'].includes(s.modal))return
 const f=s.fight||base(s),id=s.modal
 const panel=(title,html,css='')=>`<div class="cf-mask ${css}"><section class="cf-pop" role="dialog" aria-modal="true" aria-label="${e(title)}"><header><strong>${title}</strong>${button('close',icon('close',22),'cf-close',false,'关闭')}</header>${html}</section></div>`
 if(id==='A11')return panel('确认释放',aimBar(s,f),'cf-confirm')
 if(id==='cfBadge'){
   const p=f.team[f.inspect],items=resources(p)
   if(p.id==='minato')items.push('苦无 '+(p.marks||0))
   const text=items.find(t=>t.split(' ')[0]===f.badge)||items[0]
   const [name,value]=text.split(' '),[,title,hint]=value==='全'?[30,'圣盾',FieldProof.catalog.singleShield.effect]:statuses[name]
   const units={盾:'点',苦无:'枚',延迟:'点伤害',门:'门',分身:'个分身',幻影:'个幻影',钟:'口钟',免疫:'次'}
   const count=value?(['麻痹','击飞','禁锢','禁技'].includes(name)?'剩余 '+value+' 回合':value==='全'?'全挡':value+' '+(units[name]||'层')):''
   const caster=name==='标记'?'minato':name==='解'?'big_herta':''
   const owners=caster?f.team.filter(q=>q!==p&&q.id===caster):[]
   const origin=s.id==='B04'&&owners.length===1?'来自 '+seatLabel(f.team,owners[0])+' · ':''
   return panel(seatLabel(f.team,p)+' · 状态',`<nav class="cf-status-tabs">${items.map(t=>badge(t,f.inspect).replace('cf-token ',t===text?'cf-token active ':'cf-token ')).join('')}</nav><h3>${title} ${count}</h3><p>${e(origin)}${hint}</p>`,'cf-status')
 }
 if(id==='A08'){
   const p=mine(f),k=skills(f)[f.inspectSkill],why=issue(f,k)
   return panel('技能详情',`<div class="cf-reader">${art(k.art,132)}<div><h3>${e(k.name)}</h3><b>${kind(k)}　·　${payment(p,k)}${k.limited?'　限定':''}</b><p>${e(k.desc)}</p>${why?'<em>'+e(why)+'</em>':''}</div></div>${button('close','返回行动栏','cf-quiet')}`,'cf-skill-pop')
 }
 if(id==='B06'){
   const p=f.team[f.inspect]||mine(f),c=CAST[p.id],focus=mine(f),state=resources(p)
   const top=`<div class="cf-person-summary">${c?face(p.id,82):actor(p.id,78)}
   <div><h3>${e(c?.full||p.name)} <em>${p.self?'本人':focus?'距离 '+distance(f,p)+' 格':'观战'}</em></h3>
   <strong>生命 ${p.hp} / ${p.max}　${icon('bolt',14)} ${p.qi} 气</strong><p>${state.length?state.join('　·　'):'暂无附加状态'}</p></div></div>`
   const list=skills(f,p).map(k=>`<article>${art(k.art,52)}<div><b>${e(k.short)} <i>${kind(k)} ${!k.passive?'· '+resourceCost(k):''}</i></b><p>${e(k.desc)}</p></div></article>`).join('')
   const blessings=s.web&&s.mode==='tower'?K.webBlessings?.(s,p)||'':''
   const right=K.seats[f.team.length]?.[f.inspect]?.[0]<.5&&!s.web
   return panel((p.seat+1)+' 号 · 角色详情',top+`<div class="cf-scroll" tabindex="0">${blessings}${list||'<p>守层敌人 · '+e(K.guard(s))+'</p>'}</div>`,s.web?'cf-detail cf-centered':'cf-detail'+(right?' cf-opposite':''))
 }
 if(id==='B07'){
   const hints=['每次由你选择','获胜后由你行动','自动聚气，关键选择交给你','交给 AI，随时可以接管']
   return panel('操作方式',`<div class="cf-modes">${modes.slice(0,s.mode==='net'?2:4).map((m,i)=>button('cfMode:'+i,`<strong>${m}</strong>${hints[i]}${i===f.control?icon('check',21):''}`,i===f.control?'active':'')).join('')}</div>${s.mode==='net'?'<p>联机对战只允许手动或自动出拳。</p>':''}`)
 }
 if(id==='B08'){
   const team=f.players||players(f.team),who=team.find(p=>p.id===f.report)
   const entries=f.records.map(([round,text,event])=>({round,text,...event}))
   if(s.web)entries.reverse()
   const rows=CombatReport({entries,team,filter:f.report,face:p=>CAST[p.hero]?face(p.hero,29):actor(p.hero,29),
     hand:g=>handImage(g-1,23),escape:e,action:'cfLog'})
   return panel('战报 · '+(who?(who.id+1)+' 号 '+e(who.label):'全部角色'),rows,'cf-report cf-drawer')
 }
 const hint=s.mode==='tower'?(s.coop?'联机战斗仍在进行。离开后由 AI 接管。':'退出后保留楼层进度，重新进入时从本层开始。'):online(s)?'战斗仍在进行。离开后角色交由 AI 托管，重连可接管。':'退出后，本局对战进度将丢失。'
 return panel('对战菜单',`<p class="cf-consequence">${hint}</p><div class="cf-menu">${button('close','继续游戏','cf-accent')}${s.web?button('cfSettings','设置','cf-quiet'):''}${button('cfLeave','确认退出 · 回主菜单','cf-quiet')}</div>`)
}
function finishState(s,f){
 const self=mine(f),alive=f.team.filter(p=>p.hp>0)
 if(s.mode==='tower'&&!self?.hp)return 'defeat'
 if(!alive.length)return 'draw'
 if(!alive.some(q=>enemy(self,q)))return s.mode==='tower'?(s.floor===16?s.boss2?'clear':'boss':'reward'):self.clan?'team':'win'
 if(!self.hp)return alive.length>1?'out':'lose'
 return ''
}
function nextText(s,f){
 const end=finishState(s,f)
 if(end)return ({out:'离场观战',boss:'首领转阶段',reward:'选择祝福'})[end]||'查看结算'
 if(f.effect?.next)return '继续'
 return f.team.some(p=>!p.hp)?'重排站位':'下一回合'
}
function nextRound(s){
 const f=s.fight,p=mine(f),end=finishState(s,f)
 if(end){
   const story=!s.coop&&!s.web
   if(end==='boss')K.go(story?'T10':'T08',{boss2:true,story:'phase'})
   else if(end==='reward'&&s.floor%4===0&&story)K.go('T10',{story:'lost'})
   else if(end==='reward')K.go('T12')
   else if(end==='clear'&&story)K.go('T10',{won:true,story:'clear'})
   else if(['defeat','clear'].includes(end))K.go('T14',{won:end==='clear'})
   else if(end==='out')K.go('R01',{result:'lose'})
   else K.go('R04',{result:end})
   return
 }
 if(f.effect?.next){phase(s,f.effect.next);return}
 if(f.team.some(q=>!q.hp)){
   const lost=f.team.filter(q=>!q.hp)
   f.team=f.team.filter(q=>q.hp)
   phase(s,'B10',{effect:{summary:lost.map(q=>q.name).join('、')+' 离场',note:'沿原座次重新计算距离'}})
   return
 }
 f.previous=f.history
 f.previousOwner=f.owner
 f.history=f.team.map(q=>({...q}))
 f.participants=f.team.map((_,i)=>i)
 f.turn++
 s.round++
 p.push=false
 phase(s,f.team.length>=5?'A01':'A02',{owner:f.team.indexOf(p),winners:[],picks:[],target:-1,effect:null,opponent:undefined})
 autoInput(s)
}
function post(s,summary,extra={}){
 const f=s.fight
 const hits=Object.entries(extra.hits||{})
 if(!hits.length)stamp(s,summary,{source:f.team[f.owner]?.seat})
 for(const [idx,hit] of hits){
   const value=String(hit)
   const kind=value.includes('盾')?'guard':value.includes('气')?'charge':value.includes('生命')&&value.startsWith('+')?'heal':value.startsWith('−')?'hit':'buff'
   const move=extra.name||(kind==='charge'?'聚气':'普攻')
   stamp(s,summary,{kind,source:extra.source??f.team[f.owner]?.seat,target:f.team[idx]?.seat,move,result:value.replace(' 生命',''),extra:extra.note})
 }
 phase(s,'B11',{effect:{summary,...extra},notice:f.expired?'超时 · 已按默认规则处理':''})
 f.expired=false
}
function preparation(s){
 const f=s.fight,p=mine(f),other=f.team[f.owner]
 if(!other.self){
   f.opponent=f.owner
   if(p.id==='izuna'&&p.glory>=4&&f.gloryDeclined!==s.round){phase(s,'D02');return}
   if(p.id==='minato'&&other.marked){phase(s,'D07');return}
   if(p.id==='shisui_new'&&p.ghosts&&p.qi){phase(s,'D04');return}
   if(!other.qi){other.qi++;post(s,other.name+' 聚气',{hits:{[f.owner]:'+1 气'}});return}
   const victim=f.team.find(q=>enemy(other,q))
   other.qi--
   if(victim.copies)victim.copies--
   else victim.hp=Math.max(0,victim.hp-1)
   post(s,other.name+' 对 '+victim.name+' 使用普攻',{hits:{[f.team.indexOf(victim)]:'−1'}})
   return
 }
 if(p.id==='oberon')phase(s,'D06')
 else if(p.id==='emiya'&&p.qi&&!f.copies.length)phase(s,'D09')
 else if(p.id==='shisui_new'&&p.qi&&f.previous?.length&&f.previousOwner!==f.owner)phase(s,'D05')
 else actionInput(s)
}
function charge(s){
 const f=s.fight,p=mine(f),gain=1+(p.copies||0)
 p.qi+=gain
 if(p.id==='mightgai')p.gates=Math.min(8,(p.gates||0)+1)
 if(p.id==='izuna')p.glory=(p.glory||0)+gain
 if(p.id==='hashirama')p.bells=(p.bells||0)+1
 const eighth=p.gates===8&&!p.burning
 if(eighth){p.hp=Math.min(p.max,p.hp+10);p.burning=true}
 post(s,p.name+' 聚气 · +'+gain+' 气',{name:'聚气',art:CAST[p.id].charge,hits:{[f.team.indexOf(p)]:'+'+gain+' 气'},note:eighth?'八门全开 · 恢复 10 生命，持续燃烧':p.gates?'已开 '+p.gates+' 门 · 本回合与下回合无敌':'',next:endDecision(p)})
}
function endDecision(p){
 return p.curtain?'D12':p.id==='caster'?'D13':p.id==='hashirama'&&p.bells&&!p.parry?'D01':''
}
function cast(s,forged){
 const f=s.fight,p=forged?.player||mine(f),k=forged?.skill||skills(f)[f.skill],q=f.team[f.target],self=f.team.indexOf(p)
 if(!forged){
   if(!k||issue(f,k)||needsTarget(k)&&(!q||targetIssue(f,q,k)))return
   p.hp-=amount(p,k)
   p.qi=Math.max(0,p.qi-k.cost)
   if(k.limited)f.used.push(k.pay?'夜凯':k.name)
   if(k.source)f.copies=[]
   if(p.id==='caster'&&k.cost){p.shield='全';p.trips=(p.trips||0)+1;if(p.trips>=4)p.unlocked=true}
   if(['砸钟','招架'].includes(k.name))p.bells--
   if(k.name==='日影舞'){p.ghosts-=3;phase(s,'D10',{picks:[]});return}
   if(k.short==='日晕舞'){phase(s,'D11');return}
   if(k.name==='圣剑锻造'){
     if(K.forgeSkills(s).length)K.go('D14')
     else {q.qi+=3;post(s,q.name+' 无可用技能 · +3 气',{hits:{[f.target]:'+3 气'},next:'D13'})}
     return
   }
 }
 const hits={},targets=(forged?k.target:needsTarget(k))?[f.target]:forged?f.team.flatMap((t,i)=>t.hp&&(group(k)?t!==p:t===p)?[i]:[]):affected(f,k)
 let damage=({'普攻':p.id==='sakura_fy'?2:1,'木龙覆花海':2,'木龙之术':3,'仙法·真数千手':6,'漂泊九尾':1.5,'分身':2,'夜凯':5,'夕象':1,'双龙戏珠':10,'伪·螺旋剑':4,'昼虎':4,'豪火球之术':2,'螺旋丸':3,'螺旋手里剑':3,'铁锤':2,'怪力':3,'木龙之术·豪':3,'树界降诞':1,'花树界降临':2,'木人之术':3,'千鸟':2,'千鸟锐枪':2,'豪龙火':2,'豪火球':2,'宇智波流':1.5,'魔法':2,'飞雷神':.5,'断头台':4,'梦之童话':3,'砸钟':1})[k.short]||0
 if(k.short==='普攻'&&p.id==='shisui_new'){
   damage+=(p.ghosts||0)*.5;p.ghosts=Math.min(3,(p.ghosts||0)+1)
 }
 if(forged&&k.short==='日影舞')damage=8
 if(forged&&k.short==='日晕舞')damage=3
 const multiplier=p.curtain?0:p.double?2:1
 if(p.double&&damage&&!p.curtain)p.double=false
 for(const i of targets){
   const victim=f.team[i]
   const bound=victim.status?.some(v=>/^(禁锢|麻痹)/.test(v))
   const bonus=bound?({'木龙覆花海':1,'木龙之术·豪':1,'木龙之术':2,'木人之术':1})[k.short]||0:0
   const dealt=(damage+bonus)*multiplier
   if(dealt){victim.hp=Math.max(0,victim.hp-dealt);hits[i]='−'+dealt}
   const status=({'千鸟':'麻痹 1','千鸟锐枪':'麻痹 1','梦之童话':'麻痹 1','明神门':'禁锢 3','木龙覆花海':'禁锢 3','砸钟':'禁锢 1','树界降诞':'禁锢 2','花树界降临':'禁锢 2'})[k.short]
   if(status)victim.status=[...(victim.status||[]).filter(v=>!/^(禁锢|麻痹)/.test(v)),status]
 }
 if(k.short==='飞雷神'){p.marks--;q.marked=true}
 if(k.short==='飞雷神聚')p.marks++
 if(k.short==='飞雷神拔除')p.marked=false
 if(k.short==='明神门'){p.qi+=2;hits[self]='+2 气'}
 if(['影分身','分身'].includes(k.short))p.copies=(p.copies||0)+1
 if(k.short==='双龙戏珠')p.copies=0
 if(k.short==='招架')p.parry=true
 if(k.short==='圣盾加护'){q.shield='全';q.double=true;hits[f.target]='圣盾'}
 if(k.short==='仲夏夜之梦'){p.shield=3;hits[self]='+3 盾'}
 if(['恢复','治疗'].includes(k.short)){
   const heal=Math.min(p.max-p.hp,k.short==='治疗'?1:2)
   p.hp+=heal;hits[self]='+'+heal+' 生命'
 }
 const summary=k.short+' · '+(q?seatLabel(f.team,q):group(k)?'全体目标':p.name)+(p.curtain?' · 夜幕中':damage&&q?' '+hits[f.target]+' 生命':'')
 const record=forged?seatLabel(f.team,p)+' 免费施放'+k.short+(q?' → '+seatLabel(f.team,q):''):summary
 post(s,record,{source:p.seat,name:k.short,art:k.art,hits,next:forged?'D13':endDecision(p),note:forged?'卡斯特决定 · 施放者不耗气，不占限定次数':''})
}
K.forgePlayer=s=>s.fight?.team[s.fight.target]||CAST.mightgai
K.forgeTeam=s=>s.fight?.team||null
// Forge copies the effect at zero cost. The two dances resolve against one
// designated player here, unlike the normal action prompts D10 and D11.
const forgeText={
 影分身:'增加 1 个分身，可叠加。每个分身挡一次伤害，聚气额外 +1。',
 豪龙火:'造成 2 伤，下回合灼烧 1 伤，永久解锁麒麟。',
 千鸟锐枪:'造成 2 伤，麻痹 1 回合。',
 '木龙之术·豪':'造成 3 伤，已禁锢者多受 1 伤。',
 木龙覆花海:'其余玩家（含队友）受 2 伤并禁锢 3 回合，已禁锢者多受 1 伤。',
 漂泊九尾:'无敌三轮，含队友。全场 3×0.5，次轮两格内 2×1，末轮全场 4 伤。',
 断头台:'造成 4 点穿透伤害，无视护盾、无敌与圣盾。',
 断罪死:'猜拳 7 次，每胜造成 1 伤，每负回复 1 血。胜 4 次即淘汰目标。',
 树界降诞:'造成 1 伤并禁锢 2 回合，目标麻痹且失去技能。',
 木人之术:'造成 3 伤，已禁锢者多受 1 伤。',
 花树界降临:'主目标受 2 伤，邻近其他人含队友受 1 伤，均禁锢 2 回合。',
 木龙之术:'其余玩家（含队友）受 3 伤，已禁锢者多受 2 伤。',
 无限剑制:'下次猜拳必赢。锁定相邻敌人，6 回合内按原费重复用其可复制技能。',
 豪火球:'造成 2 伤，下回合末追加 1 伤。',
 宇智波流:'造成 1.5 伤并招架 1 回合。受击减半、反击 1 伤并封技，自身暂不可选。',
 日晕舞:'对同一目标连击 3 段，每段 1 伤。锻造时不接九十九。',
 日影舞:'对同一目标连击 4 段，每段 2 伤。锻造时不耗幻影。',
 '须佐·斩':'本回合无敌，回合末造成 2 伤，并解锁须佐能乎·螺旋。',
 螺旋手里剑:'目标受 3 伤。击飞目标和邻近其他人含队友，下回合只能聚气。',
 魔法:'目标受 2 伤，所有带「解」的其他玩家（含目标与队友）再受 1 伤。',
 仲夏夜之梦:'获得 3 点护盾，不叠加，保留较高值。',
 梦之童话:'对一人造成 3 伤并麻痹 1 回合，自身免疫下一次攻击。',
 圣盾加护:'任选一人（含自己和队友）获得圣盾，下次伤害翻倍。'
}
K.forgeSkills=s=>{
 const p=K.forgePlayer(s)
 if(p.id==='mightgai')return K.forge.map(k=>({...CAST.mightgai.skills[k.index],...k,detail:k.desc}))
 const list=s.fight?skills(s.fight,p):[]
 return list.flatMap((k,index)=>{
   if(k.passive||!k.cost||['圣剑锻造','投影'].includes(k.name))return []
   const desc=forgeText[k.short]||k.desc
   const detail=['日影舞','日晕舞','木龙之术','仲夏夜之梦','魔法','梦之童话','千鸟锐枪','树界降诞','木人之术'].includes(k.short)?desc:k.desc
   return [{...k,index,target:k.short==='日影舞'||needsTarget(k),name:k.short,desc,detail}]
 })
}
const seatLabel=(team,p)=>team.some(q=>q.id===p.id&&q.seat!==p.seat)?(p.seat+1)+'号'+p.name:p.name
K.forgeOptions=s=>{
 if(!s.fight)return K.targets.map(p=>({...p,key:p.id,display:p.name}))
 const p=K.forgePlayer(s),k=K.forgeSkills(s).find(k=>k.index===s.forge)
 const team=s.fight.team
 return team.filter(q=>q.hp>0&&(k?.short==='圣盾加护'||enemy(p,q))).map(q=>{
   const display=seatLabel(team,q)
   return {...q,display,key:display===q.name?q.id:'seat-'+q.seat}
 })
}
K.resolveForge=(s,index,targetKey)=>{
 if(s.id!=='D14')return false
 const skill=K.forgeSkills(s).find(k=>k.index===+index)
 if(!skill)return false
 const selected=skill.target&&K.forgeOptions({...s,forge:+index}).find(q=>q.key===targetKey)
 if(skill.target&&!selected)return false
 if(!s.fight){
   s.char='caster'
   s.group=['caster','big_herta','sasuke','oberon','minato','emiya','shisui_new','mightgai']
   s.fight=base(s)
   s.fight.team.forEach((p,i)=>{p.hp=K.targets.find(t=>t.id===p.id)?.hp||p.hp;p.qi=[5,2,1,3,3,0,2,4][i]})
   s.fight.target=7
 }
 const f=s.fight,player=K.forgePlayer(s)
 f.owner=f.team.indexOf(player)
 f.target=selected?f.team.findIndex(q=>selected.seat===undefined?q.id===selected.id:q.seat===selected.seat):-1
 s.forge=-1
 cast(s,{skill,player})
 return true
}
function useSkill(s,n){
 const f=s.fight,p=mine(f),k=skills(f)[n]
 if(!k||issue(f,k))return
 f.skill=n;f.target=-1
 if(needsTarget(k))phase(s,'A09',{},true)
 else if(confirmSkill(p,k)){phase(s,group(k)?'A10':'A11',{},true);if(s.web)s.modal='A11'}
 else cast(s)
}
function actionInput(s){
 const f=s.fight
 phase(s,'A07',{target:-1,owner:f.team.indexOf(mine(f))})
 if(f.control>=2)queue(s,950)
}
function submit(s,pick){
 const f=s.fight
 if(!requesting(f.phase))return
 const q=f.phase
 phase(s,'A03',{pick,question:q},true)
 queue(s,1080)
}
function reveal(s){
 const f=s.fight,index=f.team.indexOf(mine(f)),ids=f.participants
 let winners=[],question=f.question,two=palm(question)
 const roll=Array(f.team.length).fill(-1),others=ids.filter(i=>i!==index)
 if(ids.includes(index))roll[index]=f.pick
 others.forEach((i,j)=>{
   if(two)roll[i]=j<(f.turn%2?0:Math.max(1,Math.floor((ids.length-1)/3)))?0:1
   else roll[i]=j===0&&others.length>=2&&(question!=='A05'||!ids.includes(index))?0:1
 })
 const set=[...new Set(ids.map(i=>roll[i]))]
 if(set.length===2){
   const a=ids.filter(i=>roll[i]===set[0]),b=ids.filter(i=>roll[i]===set[1])
   if(two)winners=a.length===b.length?[]:a.length<b.length?a:b
   else winners=(set[0]+1)%3===set[1]?a:b
 }
 const next=winners.length===0?question:winners.length===1?'A06':two?'A02':'A05'
 if(!winners.length)f.turn++
 phase(s,'A04',{winners,roll,next})
 stamp(s,handResult(f),{kind:'win',move:two?'黑白配':'猜拳',winners:winners.map(i=>f.team[i].seat),
   gestures:ids.map(i=>[f.team[i].seat,roll[i]+(two?4:1)]),result:!winners.length?'平局':winners.length===1?'行动权':two?'晋级':'加赛'})
 queue(s,1780)
}
function proceed(s){
 const f=s.fight,id=f.phase
 if(requesting(id)){submit(s,0);return}
 if(id==='A03'){reveal(s);return}
 if(id==='A04'){
   if(f.winners.length)f.participants=f.winners
   if(f.next==='A06'){
     phase(s,'A06',{owner:f.winners[0]})
     queue(s,1010)
   }else {phase(s,f.next);autoInput(s)}
   return
 }
 if(id==='A06')preparation(s)
 if(id==='B10'||id==='B11')nextRound(s)
 if(id==='A07'&&f.control>=2)charge(s)
}
function queue(s,ms){
 const f=s.fight,{phase:id}=f
 K.later(()=>{if(f===s.fight&&f.phase===id&&battle(s.id)&&(!s.modal||online(s)))proceed(s)},ms/f.speed)
}
function autoInput(s){
 const f=s.fight
 if(requesting(f.phase)&&(f.control||!f.participants.includes(f.team.indexOf(mine(f)))))queue(s,1050)
}
function decide(s,choice,x,y){
 const f=s.fight,id=f.phase,definition=decisions[id]
 if(!definition)return
 const p=mine(f),a=f.opponent??1,q=f.team[a],who=f.team[x],yes=choice==='yes'
 const close=(summary,extra={})=>post(s,summary,{name:definition[2],art:CAST[definition[0]].skills[definition[1]].art,...extra})
 const backToAction=text=>{stamp(s,text);actionInput(s);message((f.expired?'超时 · ':'')+text);f.expired=false}
 const takeHit=(target=p)=>{target.hp=Math.max(0,target.hp-1);return {[f.team.indexOf(target)]:'−1'}}
 switch(id){
 case 'D01':
   if(yes){p.bells--;p.parry=true}
   close(yes?'招架生效 · 剩余 '+p.bells+' 钟':'跳过招架 · 保留 '+p.bells+' 钟');break
 case 'D02':
   if(yes){
     q.hp=Math.max(0,q.hp-2);q.status=['禁技 1'];p.glory=0
     backToAction('夺取'+q.name+'的行动权 · 对方 −2 生命')
   }else {f.owner=a;f.gloryDeclined=s.round;phase(s,'A06',{notice:'保留荣耀 · '+q.name+'行动'});queue(s,1450)}
   break
 case 'D03':
   if(yes){
     Object.assign(p,{id:q.id,name:q.name,max:q.max,hp:q.max/2,qi:q.qi,status:['夺舍']})
     close('接管'+q.name+' · '+p.hp+' 生命 / '+p.qi+' 气')
   }else close('放弃接管 · 保留原角色')
   break
 case 'D04':
   if(yes){p.qi--;p.ghosts--;close('瞬身闪避 · 剩余 '+p.qi+' 气 / '+p.ghosts+' 幻影')}
   else close('承受攻击 · −1 生命',{hits:takeHit()})
   break
 case 'D05':
   if(yes&&f.previous?.length){
     f.team=f.previous.map(t=>({...t}));f.previous=[]
     const restored=mine(f);restored.qi=Math.max(0,restored.qi-1)
     f.startN=f.team.length;s.round--
     backToAction('回溯至第 '+s.round+' 回合 · 全员归位，消耗 1 气')
   }else backToAction('跳过回溯 · 保留当前战况')
   break
 case 'D06':
   if(yes){p.qi++;p.curtain=true}
   backToAction(yes?'夜幕降临 · +1 气，本回合伤害归零':'保持进攻 · 本回合伤害正常');break
 case 'D07':
   if(choice==='dodge'&&q.marked){
     q.marked=false
     if(p.qi>=2){phase(s,'D08');return}
     close('移除标记 · 闪避成功，气不足以反击')
   }else if(choice==='target'&&who?.marked&&who!==q){
     const i=f.team.indexOf(p)
     who.marked=false;f.team[i]=who;f.team[x]=p
     f.owner=+x
     close('飞雷神换位 · '+who.name+'承受攻击',{hits:takeHit(who)})
   }else close('跳过迎击 · 承受攻击',{hits:takeHit()})
   break
 case 'D08':
   if(yes){p.qi-=2;q.hp=Math.max(0,q.hp-3)}
   close(yes?'螺旋丸命中'+q.name+' · −3 生命':'放弃反击 · 保留 '+p.qi+' 气',{hits:yes?{[a]:'−3'}:{}});break
 case 'D09':
   if(choice==='target'&&who&&who!==p){f.sub=+x;return}
   if(choice==='back'){f.sub=-1;return}
   if(choice==='copy'&&who){
     const k=projection(f,who)[y]
     if(!k||projectionIssue(f,k)||(!s.web&&f.sub!==+x))return
     f.copies=[{...k,source:who.name}];p.qi--
     backToAction('已投影 '+who.name+' · '+k.short+'，消耗 1 气')
   }else backToAction('跳过投影 · 不消耗气')
   break
 case 'D10':{
   if(choice==='undo'){f.picks.pop();return}
   if(choice==='target'&&who&&enemy(p,who))f.picks.push(+x)
   if(choice==='skip')f.picks.push(-1)
   if(choice==='fill'&&f.picks.at(-1)>=0)while(f.picks.length<4)f.picks.push(f.picks.at(-1))
   if(f.picks.length!==4)return
   const totals={},log=[]
   for(const i of f.picks){
     if(i<0){log.push('跳过');continue}
     let index=i
     for(let n=0;n<f.team.length;n++){
       const target=f.team[index]
       if(target.hp&&enemy(p,target)){
         target.hp=Math.max(0,target.hp-2)
         totals[index]=(totals[index]||0)+2;log.push(target.name);break
       }
       index=(index+1)%f.team.length
     }
   }
   close('日影舞 · 四段结算',{note:log.join(' / '),hits:Object.fromEntries(Object.entries(totals).map(([i,h])=>[i,'−'+h]))});break
 }
 case 'D11':{
   const target=f.team[f.target],n=+x||3
   const chain=n<3&&p.qi>=2&&target.hp>n
   if(chain)p.qi-=2
   const damage=n+(chain?4:0)
   target.hp=Math.max(0,target.hp-damage)
   close(n+' 段'+(chain?' → 九十九 · 消耗 2 气':' · 未追击'),{hits:{[f.target]:'−'+damage}});break
 }
 case 'D12':case 'D13':
   if(!who?.hp)return
   if(id==='D12'){p.curtain=false;who.double=true}else who.qi++
   close(seatLabel(f.team,who)+(id==='D12'?' · 下次伤害翻倍':' · 获得 1 气'),{hits:{[x]:id==='D12'?'翻倍':'+1 气'}});break
 }
}
function timeout(s){
 if(s.id==='D14'){
   const choices=K.forgeSkills(s),k=choices.find(k=>k.name==='昼虎')||choices[0]
   s.forge=k.index
   const target=K.forgeOptions(s).slice().sort((a,b)=>a.hp-b.hp)[0]
   K.resolveForge(s,k.index,target?.key)
   message('超时 · AI 代选'+k.name+(k.target?'，目标为'+target.display:''))
   return
 }
 const f=s.fight,id=f.phase
 if(id==='A07'||aiming(id)){f.expired=true;charge(s);return}
 if(requesting(id)){submit(s,0);message('超时 · 已代为出拳');return}
 if(decisions[id]){
   f.expired=true
   if(id==='D10')f.picks=Array(4).fill(f.team.findIndex(q=>enemy(mine(f),q)))
   decide(s,id==='D11'?'chain':id==='D12'||id==='D13'?'target':'no',id==='D11'?0:f.team.indexOf(mine(f)))
   return
 }
 proceed(s)
}
K.tickFight=s=>{
 if(!battle(s.id)&&s.id!=='D14'||s.modal&&!online(s)||s.seconds<=0)return
 if(['A04','B11','B10'].includes(s.fight?.phase)&&s.id!=='D14')return
 s.seconds--
 document.querySelectorAll('.scene .y-phase > span').forEach(el=>el.innerHTML=icon('clock',16)+' '+s.seconds)
 if(!s.seconds)K.action('timeout')
}
function cancelAim(s){
 const f=s.fight
 if(f.phase==='A11'&&f.target>=0&&!s.web)phase(s,'A09',{target:-1},true)
 else phase(s,'A07',{target:-1},true)
}
function handle(s,key,val,more){
 if(s.id==='D14'){
   if(key==='timeout'){timeout(s);return true}
   return
 }
 if(!battle(s.id)&&s.id!=='R01')return
 if(s.id==='R01'&&!['speed','unit','B08','B09','cfLog','cfLeave','cfSettings'].includes(key))return
 const f=s.fight??=base(s),id=f.phase,n=+val
 if(s.modal&&key==='close'&&s.modal==='A11'){cancelAim(s);return true}
 if(s.modal&&!['cfLog','cfBadge','cfMode','cfLeave','cfSettings','cfConfirm','cfCancel','timeout'].includes(key))return
 if(decisions[id]&&key!=='cfDecision'&&key!=='timeout'&&s.id!=='R01')return
 switch(key){
 case 'speed':f.speed=f.speed===1?1.5:f.speed===1.5?2:1;break
 case 'B07':
   if(f.away){f.away=false;f.control=0;message('已取回操作');break}
   s.modal=key;break
 case 'B08':case 'B09':s.modal=key;break
 case 'cfSettings':s.modal='webSettings';break
 case 'cfLeave':K.go('M02');break
 case 'cfLog':f.report=n;break
 case 'cfBadge':f.inspect=n;f.badge=more[0];s.modal='cfBadge';break
 case 'cfMode':{
   if(n>1&&s.mode==='net')break
   f.control=n;s.modal=''
   autoInput(s)
   if(id==='A07'&&n>=2)queue(s,950)
   break
 }
 case 'unit':{
   const q=f.team[n]
   if(!q)return
   if(s.id==='R01'||!aiming(id)){
     f.inspect=n;s.modal='B06';break
   }
   const p=mine(f),k=skills(f)[f.skill]
   if(!needsTarget(k))break
   const why=targetIssue(f,q,k)
   if(why){message(why);break}
   f.target=n
   if(confirmSkill(p,k)){
     phase(s,'A11',{},true)
     if(s.web)s.modal='A11'
   }else cast(s)
   break
 }
 case 'cfHand':if(requesting(id)&&n<(palm(id)?2:3))submit(s,n);break
 case 'cfNext':if(id===val)proceed(s);break
 case 'cfInfo':if(id==='A07'){f.inspectSkill=n;s.modal='A08'}break
 case 'cfCharge':if(id==='A07')charge(s);break
 case 'cfSkill':if(id==='A07')useSkill(s,n);break
 case 'cfConfirm':if(['A10','A11'].includes(id))cast(s);break
 case 'cfCancel':if(aiming(id))cancelAim(s);break
 case 'cfDecision':if(id===val)decide(s,more[0],more[1],more[2]);break
 case 'timeout':timeout(s);break
 default:return
 }
 return true
}
function back(s){
 if(!battle(s.id))return
 const f=s.fight
 if(f.phase==='D09'&&f.sub>=0)f.sub=-1
 else if(f.phase==='D10'&&f.picks.length)f.picks.pop()
 else if(decisions[f.phase])return true
 else if(aiming(f.phase))cancelAim(s)
 else s.modal='B09'
 return true
}
function key(s,k){
 if(!battle(s.id)||s.modal)return
 const f=s.fight,id=f.phase
 if(requesting(id)&&!f.control&&f.participants.includes(f.team.indexOf(mine(f)))&&/^[123]$/.test(k)&&+k<=(palm(id)?2:3)){K.action('cfHand:'+(+k-1));return true}
 if(k===' '&&id==='A07'&&f.control<2&&document.activeElement===document.body){K.action('cfCharge');return true}
}
function after(s){
 if(!battle(s.id))return
 const f=s.fight
 const log=document.querySelector('.cf-drawer .cf-scroll')
 if(log&&!s.web)log.scrollTop=log.scrollHeight
 if(s.modal||!f)return
 if(f.phase==='A09'){
   for(const target of document.querySelectorAll('.cf-aimable [data-do^="unit:"]')){
     const redraw=i=>{const line=target.closest('.cf').querySelector('.cf-pointer');if(line)line.outerHTML=pointer(f,i)}
     target.onpointerenter=target.onfocus=()=>redraw(+target.dataset.do.split(':')[1])
     target.onpointerleave=target.onblur=()=>redraw(-1)
   }
 }else if(!s.web&&!decisions[f.phase]&&!aiming(f.phase)){
   for(const b of document.querySelectorAll('.cf .y-unit [data-do^="unit:"]')){
     let timer
     b.onpointerenter=ev=>{
       if(ev.pointerType!=='mouse')return
       timer=setTimeout(()=>{
         if(!b.isConnected||!b.matches(':hover'))return
         const i=+b.dataset.do.split(':')[1],p=f.team[i],c=CAST[p.id]
         const side=K.seats[f.team.length][i][0]<.5?'right':'left'
         const stats=resources(p)
         b.closest('.cf').insertAdjacentHTML('beforeend',`<aside class="cf-peek" style="${side}:18px"><strong>${p.name}</strong><b>${p.self?'本人':'距离 '+distance(f,p)+' 格'}　${p.hp} / ${p.max} 生命　${p.qi} 气</b><p>${stats.join(' · ')||'暂无附加状态'}</p><div>${c?skills(f,p).slice(0,6).map(k=>art(k.art,32)).join(''):''}</div>点击固定查看详情</aside>`)
       },540)
     }
     b.onpointerleave=b.onpointerdown=()=>{clearTimeout(timer);b.closest('.cf')?.querySelector('.cf-peek')?.remove()}
   }
 }
 for(const b of document.querySelectorAll('.cf-card .cf-cast')){
   let timer
   const show=()=>{if(b.isConnected)K.action('cfInfo:'+b.dataset.do.split(':')[1])}
   b.oncontextmenu=event=>{event.preventDefault();show()}
   b.onpointerdown=()=>timer=setTimeout(show,460)
   b.onpointerleave=b.onpointercancel=b.onpointerup=()=>clearTimeout(timer)
 }
}
K.fightSample=key=>{
 const s=K.s
 if(key==='forgeFree'){
   K.reset('D13')
   const f=s.fight
   f.target=f.team.findIndex(t=>t.id==='hashirama')
   K.go('D14')
   K.draw()
   return
 }
 if(['final','exit','draw'].includes(key)){
   if(!battle(s.id)||!s.fight)K.reset('B01')
   const f=s.fight,p=mine(f),q=f.team.find(t=>enemy(p,t))
   f.control=0;f.away=false;p.qi=5
   f.team=[p,q];f.startN=8;f.owner=0;f.target=-1;f.used=[];s.round=12
   if(key==='final'){
     p.hp=p.max;q.hp=1
     phase(s,'A07')
   }else if(key==='draw'){
     p.hp=q.hp=0
     post(s,'回合结束 · 双方同时离场',{hits:{0:'−1',1:'−1'}})
   }else{
     p.hp=0;q.hp=q.max
     if(s.mode!=='tower'){
       const third=roster(s).find(t=>t.id!==q.id&&t.id!==p.id)
       if(third)f.team.push(third)
     }
     f.owner=1
     post(s,p.name+' 已离场',{hits:{0:'−1'}})
   }
 }else{
   const dest={tie:'A04',palmSingle:'A01',palmTie:'A01',overtime:'A05',counter:'D07',empty:'D09',stack:'D10',gate:'A11',used:'A07',down:'A07',control:'B07',reportEmpty:'B08'}[key]
   if(!dest)return
   K.reset(dest)
   const f=s.fight,p=mine(f)
   switch(key){
   case 'tie':Object.assign(f,{winners:[],roll:[0,1,2,2],next:'A02'});break
   case 'palmSingle':case 'palmTie':
     Object.assign(f,{question:'A01',roll:key==='palmTie'?[0,0,0,0,1,1,1,1]:[0,1,1,1,1,1,1,1],winners:key==='palmTie'?[]:[0],next:key==='palmTie'?'A01':'A06'})
     phase(s,'A04');break
   case 'overtime':f.participants=[1,3];s.mode='net';s.seconds=duration(s,'A05');break
   case 'counter':f.team[1].marked=false;break
   case 'empty':f.empty=true;f.sub=1;break
   case 'stack':f.picks=[1,3];break
   case 'used':p.gates=8;f.used=['夜凯'];break
   case 'down':p.push=true;break
   case 'control':s.mode='net';s.modal='';f.away=true;f.control=3;break
   case 'reportEmpty':f.records=[];break
   }
 }
 K.draw()
}
modules.push({init:initialize,enter,view(s){if(own(s.id))return field(s)},modal:overlay,handle,back,key,after})
})()
