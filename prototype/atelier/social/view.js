'use strict'
;(()=>{
const {icon,e,face,hero,art}=K
const bp=(act,html,css='',off=false,label='')=>`<button data-do="${act}" class="${css}"${off?' disabled':''}${label?' aria-label="'+e(label)+'"':''}>${html}</button>`
const quiet=(act,label)=>bp(act,label,'so-sub')
const positive=(act,label,off=false)=>bp(act,label+'<i></i>','so-primary',off)
const note=msg=>requestAnimationFrame(()=>K.toast(msg))
const close=()=>bp('close',icon('close',21),'so-x',false,'关闭')
const num=n=>String(n).padStart(2,'0')
const lobby=id=>/^N0[1-3]$/.test(id)
const room=id=>/^N0[4-9]$/.test(id)
const watching=id=>/^R0[1-3]$/.test(id)
const report=id=>/^R0[5-7]$/.test(id)
const me=s=>s.members.find(p=>p.me)
const capacity=s=>s.kind==='2v2'?4:s.limit
const towerCode='168168'
const serverDown=s=>s.server.trim()==='offline'
const offline=s=>s.netOffline||serverDown(s)
const publicList=K.list,canStart=K.canStart
K.list=s=>offline(s)?{rooms:[],page:1,total:1}:publicList(s)
K.canStart=s=>s.swap<0&&(s.kind==='tower'?!!me(s)?.id:canStart(s)&&(!s.host||!s.members.some(p=>p.disconnected)))

function chat(s,nick,text,id,own=false){
 s.messages.push({nick,text,id,own})
 if(s.messages.length>60)s.messages.shift()
 if(s.modal!=='N09'&&!own)s.unread++
}
K.roomMessage=(s,nick,text)=>chat(s,nick,text,s.members.find(p=>p.nick===nick)?.id)
function messages(s){
 s.messages=[];s.unread=0;s.chat=''
 const peers=s.members.filter(p=>!p.me&&!p.ai)
 if(!peers.length)return
 const a=peers[0],b=peers[1]||a
 chat(s,a.nick,'都到齐了就开吧。',a.id)
 chat(s,b.nick,'我想试试新阵容，等我选好角色就准备。',b.id)
}
function fillAI(s){
 if(s.members.length>=capacity(s))return
 let n=1
 while(s.members.some(p=>p.nick==='AI '+n))n++
 const id=K.ids.find(id=>s.members.every(p=>p.id!==id))
 s.members.push(K.ai(id,n))
}
function newRoom(s,kind,code,host,guests=0,limit=4){
 if(!s.nick.trim())note('昵称留空，已使用「玩家」')
 s.nick=s.nick.trim()||'玩家'
 const members=Array.from({length:guests},(_,i)=>({
   id:['emiya','hashirama','caster'][i],nick:['深海拾光','琥珀','小夜曲'][i],host:!i,ready:true,me:false,ai:false
 }))
 members.push({id:s.char,nick:s.nick,me:true,host,ai:false,ready:false})
 Object.assign(s,{roomDefaults:[...s.times],times:host?[...s.times]:[...K.times],lobbyLimit:s.limit,
   limit:kind==='tower'?3:kind==='2v2'?4:limit,mode:'net',host,kind,roomCode:code,members,swap:-1,ready:false,webTower:false})
 messages(s)
 K.go('N04')
}
function checkRoom(code){
 if(!/^\d{6}$/.test(code))return '请输入完整的六位房间码'
 if(code===towerCode)return ''
 const r=K.rooms.find(r=>r.code===code)
 if(!r)return '没有找到这个房间，请核对房间码'
 return r.state==='可加入'?'':'房间'+r.state+'，请换一间'
}
K.joinRoom=(s,code)=>{
 const err=checkRoom(code)
 if(err){note(err);return false}
 if(code===towerCode){
   if(s.web)newRoom(s,'tower',code,false,1)
   else K.joinTower(s,code)
 }else{
   const r=K.rooms.find(r=>r.code===code)
   newRoom(s,r.mode==='2 对 2'?'2v2':'ffa',code,false,r.n,r.max)
 }
 return true
}
K.retryRoom=s=>{
 const kind=s.connectKind
 s.connectKind=''
 if(kind==='refresh'){K.go('N01');note('已连接匹配服务');return}
 if(kind)newRoom(s,kind,s.roomCode,true,0,s.limit)
 else K.joinRoom(s,s.roomCode)
}
function connect(s,kind,code){
 if(s.modal==='soConnect')return
 const err=kind?'':checkRoom(code)
 if(err){note(err);return}
 s.modal='soConnect';s.connectKind=kind
 s.roomCode=kind?(kind==='tower'?towerCode:'521084'):code
 K.later(()=>{
   if(s.modal!=='soConnect')return
   s.modal=''
   if(serverDown(s))K.go('X02')
   else K.retryRoom(s)
 },850)
}
function start(s){
 if(s.kind==='tower'){K.startTower(s,s.members);return}
 const group=s.members.map(p=>p.id)
 K.go('B01',{mode:'net',meSeat:s.members.indexOf(me(s)),group,count:group.length,result:'win',char:me(s).id,swap:-1,preview:'',full:false})
}
function copyRoom(s){
 const code=s.roomCode
 const manual=()=>{if(room(s.id)&&s.roomCode===code){s.modal='soManual';K.draw()}}
 if(!navigator.clipboard?.writeText)return manual()
 navigator.clipboard.writeText(code).then(()=>{if(room(s.id))note('房间码 '+code+' 已复制')},manual)
}
function openRoomDialog(s,id){
 s.modal=id
 if(id==='N08')s.times.forEach((t,i)=>s['limitEdit'+i]=t)
 if(id==='N09')s.unread=0
 if(id==='N07')s.bot=s.members.findIndex(p=>p.ai)
}
const clampTime=(s,i,step=0)=>Math.min(120,Math.max(3,Math.round(Number(s['limitEdit'+i])||0)+step))
function seat(s,i){
 const p=s.members[i]
 if(!p)return
 if(!s.host){
   if(!p.id){note(p.nick+' 尚未选择角色');return}
   s.preview=p.me?'':p.id;s.previewSeat=i;s.pose=0;s.gate=false
 }else if(s.swap>=0){
   const j=s.swap
   s.swap=-1
   if(j===i)return
   s.members[i]=s.members[j];s.members[j]=p
   note('已交换 '+(j+1)+' 号席和 '+(i+1)+' 号席')
 }else if(p.ai){
   s.bot=i;s.modal='N07'
 }else s.swap=i
}
function roomAction(s,key,val,more){
 if(key==='host'&&(lobby(s.id)||s.web&&val==='tower')){connect(s,val);return true}
 if(lobby(s.id)){
   if(key==='room'||key==='join'){connect(s,'',val||s.code);return true}
   if(key==='soRetry'&&offline(s)){K.go('X02',{roomCode:'',connectKind:'refresh'});return true}
   return
 }
 if(!room(s.id))return
 const mine=me(s)
 switch(key){
 case 'pick':
   if(val!==mine.id&&s.ready){mine.ready=s.ready=false;note('已更换角色，准备已取消')}
   mine.id=s.char=val;s.preview='';s.pose=0;s.gate=false;s.swap=-1;break
 case 'roomCopy':copyRoom(s);break
 case 'N08':case 'N09':openRoomDialog(s,key);break
 case 'seat':seat(s,+val);break
 case 'addAI':
   if(s.host&&s.swap<0)fillAI(s)
   break
 case 'soMove':case 'soRemove':
   if(!s.host||!s.members[s.bot]?.ai)return true
   if(key==='soMove')s.swap=s.bot
   else {s.members.splice(s.bot,1);s.swap=-1}
   s.modal='';break
 case 'soTime':
   if(s.host)s['limitEdit'+val]=clampTime(s,+val,+more[0])
   break
 case 'soApply':
   if(s.host){s.times=s.times.map((_,i)=>clampTime(s,i));note('操作时限已应用到本房间')}
   s.modal='';break
 case 'send':{
   const text=s.chat.trim()
   if(!text){note('请输入消息');break}
   chat(s,s.nick,text,s.char,true)
   s.chat=''
   const peer=s.members.find(p=>!p.me&&!p.ai&&!p.disconnected)
   const log=s.messages
   if(peer)setTimeout(()=>{
     if(s.messages!==log||!room(s.id))return
     chat(s,peer.nick,'收到！',peer.id)
     K.draw()
   },1750)
   break}
 case 'roomStart':
   if(!K.canStart(s))break
   if(s.host)start(s)
   else {mine.ready=s.ready=!s.ready;note(s.ready?'已准备，等待房主开始':'已取消准备')}
   break
 case 'leaveRoom':K.go('N01');break
 default:return
 }
 return true
}

function networkView(s,v){
 if(lobby(s.id)){
   const html=VARIANTS[v]('N01',s,K)
   if(s.web)return `<div class="so-web-lobby">${html}<section class="so-invite">
     <h2>和好友一起玩</h2><p>创建房间，把六位房间码发给好友。</p>
     ${positive('host:tower',icon('tower',23)+'慈悲尖塔 · 合作建房')}</section></div>`
   if(offline(s))return `<div class="so-offline">${html}<div>${icon('phone',38)}尚未连接匹配服务${quiet('soRetry','重试连接')}</div></div>`
   return html
 }
 if(!room(s.id))return
 let html=VARIANTS[v]('N04',s,K)
 if(s.kind==='tower')html=html.replace('自由混战','慈悲尖塔').replace('开始对战','开始闯关')
 const preview=s.preview&&s.members[s.previewSeat]
 return html+(preview?bp('seat:'+s.members.indexOf(me(s)),icon('back',16)+'我的角色 <span>预览 · '+e(preview.nick)+'</span>','so-return'+(s.full?' so-expanded':'')):'')
}
function roomModal(s){
 const panel=(title,type,content,extra='')=>`<div class="so-shade"><section class="so-sheet so-${type}" role="dialog" aria-modal="true" aria-label="${title}">
   <header><h2>${title}</h2>${extra}${close()}</header>${content}</section></div>`
 switch(s.modal){
 case 'soConnect':
   return panel(s.connectKind?'创建房间':'加入房间','dial',`<div>${icon('phone',44)}<span>正在连接服务器…</span></div>${quiet('close','取消连接')}`)
 case 'soManual':
   return panel('复制房间码','code',`<p>浏览器未允许复制，请手动复制房间码。</p><input aria-label="房间码" readonly value="${e(s.roomCode)}">`)
 case 'N07':{
   const bot=s.members[s.bot]
   return panel('管理 AI','bot',`<div class="so-id">
     <div>${face(bot.id,110)}</div><section><b>${num(s.bot+1)} 号席　/　${e(bot.nick)}</b><strong>${CAST[bot.id].name}</strong>
     <span>${CAST[bot.id].role.split(' / ').slice(0,2).join(' · ')}</span></section></div>
     <footer>${quiet('soRemove',icon('minus')+'移除 AI')}${positive('soMove',icon('repeat')+'调整站位')}</footer>`)}
 case 'N08':
   return panel('房内时限','limits',`<div class="so-edit">${K.timeLabels.map((label,i)=>{
     const value=clampTime(s,i)
     const step=(n,symbol)=>bp('soTime:'+i+':'+n,icon(symbol,21),'',n<0?value<=3:value>=120,(n<0?'减少':'增加')+label+'时限')
     return `<div><span>${label}</span>${s.host?step(-1,'minus')+`<input type="number" min="3" max="120" data-field="limitEdit${i}" aria-label="${label}秒数" value="${e(s['limitEdit'+i])}">`+step(1,'plus'):`<b>${s.times[i]} 秒</b>`}</div>`
   }).join('')}</div><footer>${s.host?quiet('close','取消')+positive('soApply',icon('check')+'应用到本房间'):quiet('close','返回房间')}</footer>`,
     `<span>${s.host?'3 – 120 秒':'仅房主可调整'}</span>`)
 case 'N09':
   return panel('房间聊天','chat',`<div class="so-history" tabindex="0" role="log" aria-label="聊天记录">
     ${s.messages.map(m=>`<article class="${m.own?'so-own':''}"><span>${m.id?face(m.id,42):icon('users')}</span>
       <div><b>${e(m.nick)}${m.own?' · 我':''}</b><p>${e(m.text)}</p></div></article>`).join('')||`<p class="so-empty">${icon('chat',42)}还没有消息</p>`}
     </div><footer><input data-field="chat" placeholder="发消息给房间成员" aria-label="聊天消息" value="${e(s.chat)}" maxlength="200" autocomplete="off">${positive('send','发送')}</footer>`,
     `<span>${icon('users',17)} ${s.members.length} 人</span>`)
 }
}

// Snapshot the revealed hands only. Seat numbers survive movement, repeats and elimination.
const stockOutcome=K.outcome
const gestures=['石头','剪刀','布','手心','手背']
const frameMembers=f=>f.team.map(p=>({
 id:p.id,name:p.name,seat:p.seat+1,hp:p.hp,qi:p.qi,gates:p.gates,unlocked:p.unlocked,glory:p.glory,
 status:[p.shield&&'护盾',p.gates&&p.gates+' 门',p.burning&&'燃烧',p.push&&'击飞',...(p.status||[])].filter(Boolean).join(' · ')
}))
function capture(s){
 const f=s.fight
 if(s.id==='B01'&&f&&!f.initial)f.initial=frameMembers(f)
 if(!f||s.mode==='tower'||!['A04','B11'].includes(s.id))return
 const frames=f.frames??=[]
 const state=frameMembers(f)
 if(s.id==='A04'){
   if(f.lastRoll===f.roll)return
   f.lastRoll=f.roll
   const hands={},winners=f.winners.map(i=>state[i].seat)
   f.roll.forEach((h,i)=>{if(h>=0&&state[i])hands[state[i].seat]=h+(f.question==='A01'?3:0)})
   frames.push({round:s.round,extra:f.question==='A05',hands,winners,state,actions:[]})
   return
 }
 const fx=f.effect
 if(!fx||f.lastEffect===fx)return
 f.lastEffect=fx
 if(frames.at(-1)?.round!==s.round)frames.push({round:s.round,extra:false,hands:{},winners:[],state,actions:[]})
 const frame=frames.at(-1),who=state[f.owner]||state.find(p=>p.id===s.char)
 const name=fx.name||(/聚气/.test(fx.summary)?'聚气':/普攻/.test(fx.summary)?'普攻':'')
 const skill=CAST[who.id]?.skills.find(k=>k.short===name)
 const hits=Object.entries(fx.hits||{}).flatMap(([i,h])=>state[i]?[{...state[i],change:String(h)}]:[])
 const target=hits.map(t=>t.name+' '+t.change+(t.change.startsWith('−')?' 血':'')).join('、')
 const text=target?target+(fx.note?' · '+fx.note:''):fx.summary
 frame.actions.push({seat:who.seat,id:who.id,name,art:fx.art||skill?.art||CAST[who.id]?.charge,text,hits})
 frame.state=state
}
function score(players,frames,sample=false){
 const actions=frames.flatMap(f=>f.actions)
 const sum=arr=>arr.reduce((a,t)=>a+(parseFloat(t.change.slice(1))||0),0)
 return players.map(p=>{
   const mine=actions.filter(a=>a.seat===p.seat)
   const wins=frames.filter(f=>f.winners.length===1&&f.winners[0]===p.seat)
   const strikes=mine.flatMap(a=>a.hits).filter(t=>t.change.startsWith('−'))
   const taken=actions.flatMap(a=>a.hits).filter(t=>t.seat===p.seat&&t.change.startsWith('−'))
   const heals=mine.flatMap(a=>a.hits).filter(t=>/^\+.+生命/.test(t.change))
   const block=mine.filter(a=>['招架','幻影瞬身','飞雷神 · 迎击'].includes(a.name)&&!/跳过|承受/.test(a.text)).length
   const unlock=p.gates>=8?'夜凯 · 夕象':p.unlocked?'圣剑锻造':p.glory>=4?'宇智波的荣耀':''
   return {...p,wins:wins.length,bonus:wins.filter(f=>f.extra).length,taken:sample?CAST[p.id].hp-p.hp:sum(taken),hits:sample?p.hits:strikes.length,
     damage:sample?p.damage:sum(strikes),skills:mine.filter(a=>a.name&&a.name!=='聚气').length,charges:mine.filter(a=>a.name==='聚气').length,
     heal:sum(heals),block,shield:0,impose:0,stun:0,unlock}
 })
}
function outcome(s){
 const f=s.fight
 if(!f||s.result==='empty'||s.webTower)return stockOutcome(s)
 const frames=f.frames||[],members=new Map()
 for(const p of f.initial||[])members.set(p.seat,{...p,hp:0})
 for(const snap of frames)for(const p of snap.state)members.set(p.seat,p)
 for(const p of f.team)members.set(p.seat+1,{...p,seat:p.seat+1})
 const alive=f.team.filter(p=>p.hp>0),clan=alive[0]?.clan
 const undecided=['early','draw'].includes(s.result)
 const team=clan&&!undecided&&alive.every(p=>p.clan===clan)
 const players=score([...members.values()].map(p=>{
   const won=!undecided&&(team?(p.seat<=2?1:2)===clan:p.hp>0)
   const round=frames.find(f=>f.state.some(m=>m.seat===p.seat&&!m.hp))?.round
   return {...p,me:p.seat===(s.meSeat??0)+1,won,status:p.hp?'剩余 '+p.hp+' 血':round?'第 '+round+' 回合离场':'已离场'}
 }),frames).sort((a,b)=>b.won-a.won||!!b.hp-!!a.hp||a.seat-b.seat)
 const champs=players.filter(p=>p.won)
 const title=team?(clan===1?'甲':'乙')+'队获胜':s.result==='early'?'提前结算':s.result==='draw'?'平局':champs.some(p=>p.me)?'胜利':'战斗结束'
 const winner=champs.length?'胜者　'+champs.map(p=>p.name).join('、'):'本局未决出胜者'
 const prediction=s.prediction&&s.result!=='early'?(champs.some(p=>p.seat===s.prediction)?' · 预测命中':' · 未猜中'):''
 return {title,winner,players,summary:s.round+' 回合 · '+frames.filter(f=>f.extra).length+' 次加赛'+prediction}
}
K.outcome=outcome

// The exhibition result uses the common eight-seat fixture. Interactive bouts use f.frames above.
function sampleFrames(players){
 if(!players.length)return []
 const frames=[],seats=[...players].sort((a,b)=>a.seat-b.seat)
 const plays=[[1,-1],[7,0,8],[2,2,7],[3,5],[4,3,3],[6,3,5],[1,-1],[2,2,4],[3,3,1],[1,3,3],[2,0,1],[1,2,2]]
 const end=p=>p.hp||p.status==='仍在场上'?13:Number(p.status.match(/\d+/)?.[0])||12
 for(const [index,[seat,k,target]] of plays.entries()){
   const round=index+1,extra=[7,8,9].includes(round)
   const alive=seats.filter(p=>end(p)>=round)
   const actor=alive.find(p=>p.seat===seat)||alive[0]
   const other=alive.find(p=>p.seat===target&&p!==actor)||alive.find(p=>p!==actor)||actor
   const c=CAST[actor.id],skill=c.skills[k],charge=k===-1||!skill||skill.passive
   const palms=alive.length>=5,hand=palms?3+index%2:index%3
   const state=alive.map(p=>{
     const max=CAST[p.id].hp
     const hp=p.status==='仍在场上'?Math.min(3,max):p.hp
     return {seat:p.seat,id:p.id,name:p.name,hp:end(p)===round?0:round===12?hp:Math.max(1,Math.round(max-(max-hp)*index/(end(p)-1))),
       qi:index?(p.seat+round)%5:p===actor?1:p.id==='caster'?5:0,status:p.id==='mightgai'?Math.ceil(round/3)+' 门':p.id==='caster'&&round>4?'护盾':''}
   })
   const snap={round,state,extra:false,winners:[actor.seat],hands:{},actions:[]}
   for(const p of alive)snap.hands[p.seat]=p===actor?hand:palms?7-hand:(hand+1)%3
   if(extra&&alive.length>2){
     const rival=alive.find(p=>p!==actor)
     frames.push({...snap,state:frames.at(-1).state.filter(p=>p.hp>0),hands:{...snap.hands,[rival.seat]:hand},winners:[actor.seat,rival.seat],actions:[]})
     snap.extra=true;snap.hands={[actor.seat]:hand,[rival.seat]:(hand+1)%3}
   }
   const targetName=charge||!target?actor.name:other.name
   const damage=skill?.desc.match(/造成\s*([\d.]+)\s*点/)?.[1]
   const effect=charge?'获得 1 气':skill.short==='明神门'?'获得 2 气':skill.short==='圣盾加护'?'获得圣盾':damage?damage+' 点伤害':skill.desc
   snap.actions.push({seat:actor.seat,id:actor.id,name:charge?'聚气':skill.short,art:charge?c.charge:skill.art,text:targetName+' · '+effect,hits:[]})
   frames.push(snap)
 }
 return frames
}
function book(s){
 const data=outcome(s)
 const frames=!data.players.length?[]:s.fight?s.fight.frames||[]:sampleFrames(data.players)
 if(!s.fight){
   data.players=score(data.players,frames,true).map(p=>({...p,block:[3,1,4,2,0,0,1,0][p.seat-1],shield:p.id==='caster'?2:0}))
 }
 return {...data,frames}
}

const cheers=['精彩！','加油！','好险！','漂亮的反击！']
const live=s=>s.fight.team.filter(p=>p.hp>0)
function seedWatch(s,id){
 s.count=5;s.round=8;s.result='lose'
 if(id==='R03')s.mode='net'
 const team=K.party(s).map((id,seat)=>({id,seat,name:CAST[id].name,hp:[0,4,5,3,2][seat],max:CAST[id].hp,qi:[0,2,3,1,0][seat],self:!seat}))
 s.fight={team,startN:5,speed:1,phase:'B11',records:[[7,'千手柱间 发动明神门。'],[8,'迈特凯 已离场。']],frames:[],used:[],copies:[],report:-1}
 s.fight.frames.push({round:s.round,extra:false,hands:{1:4,2:3,3:4,4:4,5:4},winners:[2],state:frameMembers(s.fight),
   actions:[{seat:2,id:'emiya',name:'普攻',art:CAST.emiya.skills[0].art,text:'迈特凯 · 1 点伤害',hits:[{seat:1,change:'−1'}]}]})
 if(id!=='R01')s.modal=id
}
function watch(s){
 const f=s.fight,mine=f.team.find(p=>p.self),pick=f.team.find(p=>p.seat+1===s.prediction)
 const paused=s.watchOver?'对战结束':s.web||s.mode==='net'?'对战仍在进行':'观战中'
 const field=K.combatField?.(s,{spectate:true})||K.battle(s,{team:live(s),phase:'观战中',time:false})
 return field+`<footer class="so-watch"><div class="so-retired"><i>${face(mine.id,83)}</i><div>
   <strong>${mine.name} <small>已离场</small></strong>
   ${bp(s.web?'R03':'R02',icon(s.web?'chat':'eye',19)+(s.web?'应援':'观战选项')+icon('next',14),'so-option',s.watchOver)}</div></div>
   <div class="so-signal"><span>${icon('eye',17)} ${paused}　·　剩余 ${live(s).length} 人</span>
   <strong>${s.watchLine|| (pick?'你看好 '+pick.name+' 获胜':s.web?'为场上的玩家应援':'你已离场，可以继续观战')}</strong></div>
   ${bp('soNext',icon('play',21)+(s.watchOver?'查看结算':'观看下一段'),'so-skip')}</footer>`
}
function watchModal(s){
 const list=live(s),locked=s.prediction,chosen=s.fight.team.find(p=>p.seat+1===locked)
 const isNet=s.mode==='net'||s.web
 const cheer=s.modal==='R03',delay=!s.web&&s.cheerUntil>Date.now()
 const header=cheer?'观战应援':'预测谁能赢'
 const body=cheer?`<div class="so-cheers">${cheers.map((t,i)=>bp('soCheer:'+i,icon('chat',20)+t,'',delay)).join('')}</div>`:
   `<div class="so-picks">${list.map(p=>{
     const on=(locked||s.tentative)===p.seat+1
     return bp('soBet:'+(p.seat+1),`<i>${face(p.id,66)}</i><strong>${p.name}</strong><span>${num(p.seat+1)} 席 · ${p.hp} 血</span>${on?icon('check',17):''}`,on?'so-on':'',!!locked)
   }).join('')}</div>`
 const help=cheer?(delay?'应援间隔 3 秒 · 请稍候':'选择一句话为场上玩家加油'):locked?'看好 '+chosen.name+' · 仅本局记录':'选择一位存活者 · 仅本局记录'
 return `<div class="so-shade so-audience"><section class="so-options" role="dialog" aria-modal="true" aria-label="${header}">
   <header><h2>${header}</h2><span>${help}</span>${close()}</header>${body}
   <footer>${cheer?quiet(s.web?'close':'R02',icon('back',17)+(s.web?'继续观战':'观战选项')):
   (isNet?quiet('R03',icon('chat',19)+'应援'):quiet('soStop','立即结算')+quiet('again','原阵容重开'))+
   (s.tentative?quiet('close','取消')+positive('soCommit','确认预测'):positive('close','继续观战'))}</footer>
   ${isNet?'<small>联机对战仍在进行</small>':''}</section></div>`
}
function advanceWatch(s){
 if(s.watchOver){K.go('R04',{result:'lose'});return}
 const active=live(s),p=active[0],q=active.findLast(t=>t!==p&&(!p.clan||p.clan!==t.clan))
 if(!q){K.go('R04',{result:'lose'});return}
 const defeat=q.hp
 q.hp=0;s.round++
 s.watchLine=p.name+' 击败了 '+q.name
 s.fight.records.push([s.round,s.watchLine])
 const hands=Object.fromEntries(active.map(t=>[t.seat+1,t===p?0:1]))
 const action={seat:p.seat+1,id:p.id,name:'',text:s.watchLine,hits:[{seat:q.seat+1,change:'−'+defeat}]}
 ;(s.fight.frames??=[]).push({round:s.round,extra:false,winners:[p.seat+1],hands,state:frameMembers(s.fight),actions:[action]})
 s.watchOver=live(s).every(t=>t===p||p.clan&&t.clan===p.clan)
}
function watchAction(s,key,val){
 switch(key){
 case 'R02':case 'R03':
   if(s.watchOver){K.go('R04',{result:'lose'});break}
   s.modal=key;s.tentative=0;break
 case 'soBet':
   if(!s.prediction)s.tentative=s.tentative===+val?0:+val
   break
 case 'soCommit':
   if(!s.tentative||s.prediction)break
   s.prediction=s.tentative;s.tentative=0;s.modal='';s.watchLine='';s.id='R01'
   break
 case 'soCheer':
   if(!s.web&&s.cheerUntil>Date.now())break
   s.modal='';s.id='R01'
   s.cheerUntil=Date.now()+3000
   s.fight.records.push([s.round,s.nick+'　'+cheers[val]])
   note('已发送应援　'+cheers[val]);break
 case 'soNext':advanceWatch(s);break
 case 'soStop':if(s.mode!=='net'&&!s.web)K.go('R04',{result:'early'});break
 default:return
 }
 return true
}

const columns=[['wins','猜拳胜出'],['bonus','加赛胜出'],['damage','造成伤害'],['taken','承受伤害'],['block','抵挡伤害'],['heal','治疗量'],['skills','施放技能'],['charges','聚气次数'],['impose','施加麻痹'],['stun','受到麻痹'],['shield','护盾格挡'],['hp','最终生命']]
const noData=msg=>`<div class="so-empty">${icon('book',44)}${msg}${quiet('R04',icon('back',18)+'返回结算')}</div>`
const reportNav=s=>[['R05','chart','战斗统计'],['R06','play','逐回合回放'],['R07','book','技能记录']].map(([id,symbol,title])=>bp(id,icon(symbol,18)+title,id===s.id?'so-on':'')).join('')
const active=(s,players)=>players.find(p=>p.seat===s.statSeat)||players.find(p=>p.me)||players[0]
const tag=p=>p.me?'<em>我</em>':num(p.seat)
function stats(s,{players}){
 if(!players.length)return noData('本局没有战斗数据')
 const p=active(s,players)
 const compare=players.map(q=>bp('soWho:'+q.seat,`<span>${tag(q)}</span><i>${face(q.id,43)}</i><strong>${q.name}</strong>
   ${[q.wins,q.damage,q.taken,q.block,q.heal].map(n=>`<b>${n}</b>`).join('')}`,q===p?'so-on':'')).join('')
 const details=columns.map(([field,label])=>{
   const top=Math.max(1,...players.map(q=>q[field]))
   return `<div><span>${label}</span><i style="--bar:${100*p[field]/top}%" class="${p[field]===top?'so-best':''}"></i><b>${p[field]}</b></div>`
 }).join('')
 const nick=s.mode==='net'?s.members[p.seat-1]?.nick:''
 return `<section class="so-compare so-paper" style="--row:${Math.min(74,Math.floor(336/players.length))}px"><header><h2>全员对比</h2><span>${icon('users',17)} ${players.length} 人</span></header>
   <div><span>席</span><i></i><span>角色</span><span>胜出</span><span>伤害</span><span>承伤</span><span>抵挡</span><span>治疗</span></div>
   ${compare}</section>
 <section class="so-details">
   <div class="so-profile"><i>${face(p.id,113)}</i><div><small>${num(p.seat)} 号席 ${p.me?'· 我':''} ${e(nick)}</small>
   <h2>${p.name}</h2><span>${p.won?icon('trophy',17)+' 胜者　':''}${p.status}</span></div>
   <nav>${quiet('soPerson:-1',icon('back',15)+'上一人')}${quiet('soPerson:1','下一人'+icon('arrow',15))}</nav></div>
   <div class="so-bars">${details}</div>
   <footer>${p.unlock?`<b>已解锁　${p.unlock}</b>`:`<span>${icon('chart',18)}　全场施放 ${players.reduce((n,q)=>n+q.skills,0)} 次技能</span>`}
     <span><i></i>该项最高</span></footer>
 </section>`
}
const hand=(h,size=32)=>h==null?'':`<i class="so-hand" aria-label="${gestures[h]}" style="width:${size}px;height:${size}px;background-image:url('${K.src}${h>2?'interface/duelist_hands':'gesture_icons'}.png');background-size:${h>2?200:300}% 100%;background-position:${h>2?(h-3)*100:h*50}% center"></i>`
const promotion=f=>Object.values(f.hands).some(h=>h>2)?'晋级猜拳':'进入加赛'
const outcomeCaption=f=>f.winners.length>1?promotion(f):f.winners.length===1?'获得行动权':Object.keys(f.hands).length?'平局 · 重新出拳':'行动结算'
const lead=f=>f.state.find(p=>p.seat===f.winners[0])||f.state.find(p=>p.seat===f.actions[0]?.seat)||f.state[0]
const roundLabel=f=>'第 '+num(f.round)+' 回合'+(f.extra?'　加赛':'')
function replay(s,{frames}){
 if(!frames.length)return noData('本局没有猜拳记录')
 const i=s.cursor,f=frames[i],p=lead(f),last=frames.length-1
 if(s.timeline)return `<section class="so-paper so-list">
   <header><h2>回合列表</h2>${quiet('soList',icon('play',16)+'返回播放')}</header>
   <div data-scroll="soRounds">${frames.map((r,n)=>{
     const who=lead(r)
     return bp('soJump:'+n,`<b>${roundLabel(r)}</b>${face(who.id,44)}<strong>${r.winners.length===1?who.name+' ':''}${outcomeCaption(r)}</strong>
       <i>${Object.values(r.hands).map(h=>hand(h,25)).join('')}</i><span>${r.actions.map(a=>a.name||a.text).join('、')}</span>${icon('next',17)}`,n===i?'so-on':'')
   }).join('')}</div></section>`
 const action=f.actions.map(a=>`<div>${a.art?art(a.art,44):icon('sword',31)}<span>${a.name?'<b>'+e(CAST[a.id].name)+' · '+e(a.name)+'</b>':''}${e(a.text)}</span></div>`).join('')
 const moment=f.winners.length>1?f.winners.map(n=>f.state.find(p=>p.seat===n)?.name).join('、'):f.winners.length===1?p.name:''
 const rows=f.state.map(q=>`<div class="${f.winners.includes(q.seat)?'so-best':''}"><small>${num(q.seat)}</small>${face(q.id,36)}
  <strong>${q.name}</strong><span>${hand(f.hands[q.seat],29)}${gestures[f.hands[q.seat]]||'—'}</span>
  <b>${q.hp} 血</b><b>${q.qi} 气</b><small title="${e(q.status)}">${q.hp?e(q.status)||'—':'已离场'}</small></div>`).join('')
 return `<div class="so-feature"><i>${hero(p.id,302,351)}</i>
   <h2>${roundLabel(f)}</h2><div class="so-badge">${hand(f.hands[p.seat],64)}</div>
   <strong>${moment} <span>${outcomeCaption(f)}</span></strong></div>
   <section class="so-paper so-state" style="--row:${Math.min(74,Math.floor(304/f.state.length))}px"><header><h2>回合快照</h2><span>手势　/　生命　/　气　/　状态</span></header>${rows}</section>
   <div class="so-caption">${action||`<div>${icon('repeat',28)}${f.winners.length>1?'晋级者通过猜拳争夺行动权。':'本轮没有行动。'}</div>`}</div>
   <footer class="so-transport">
     <div class="so-rail">${frames.map((r,n)=>bp('soJump:'+n,'',(n===i?'so-now ':n<i?'so-done ':'')+(r.extra?'so-extra':''),false,roundLabel(r))).join('')}</div>
     ${quiet('soList',icon('list',18)+'列表')}<span>${i+1} / ${frames.length}</span>
     ${bp('soJump:0','首回','',!i)}${bp('soStep:-1',icon('back',18)+'上一条','',!i)}
     ${bp('soPlay',icon(s.playing?'pause':'play',19)+(s.playing?'暂停':i===last?'重播':'自动'),'so-run',!last)}
     ${bp('soStep:1','下一条'+icon('arrow',18),'',i===last)}${bp('soJump:'+last,'末回','',i===last)}
     ${bp('soSpeed',s.rate+'×','so-rate',false,'回放速度 '+s.rate+' 倍')}</footer>`
}
function skills(s,{players,frames}){
 const actions=frames.flatMap((f,i)=>f.actions.filter(a=>a.name&&a.name!=='聚气').map(a=>({...a,round:f.round,index:i})))
 if(!actions.length)return noData('本局没有技能记录')
 const row=a=>bp('soJump:'+a.index,`<span>第 ${num(a.round)} 回合</span>${art(a.art,52)}
   <div><strong>${num(a.seat)} · ${CAST[a.id].name}　<b>${e(a.name)}</b></strong><small>${e(a.text)}</small></div>${icon('next',18)}`)
 const grouped=players.map(p=>{
   const mine=actions.filter(a=>a.seat===p.seat)
   return mine.length?`<h3>${face(p.id,37)} ${num(p.seat)} 席　${p.name}<small>${mine.length} 次</small></h3>${mine.map(row).join('')}`:''
 }).join('')
 const top=[...players].sort((a,b)=>b.skills-a.skills)[0]
 return `<div class="so-topcast"><h2>全场施放 <b>${actions.length}</b> 次</h2>
   <i>${hero(top.id,316,380)}</i><strong>${top.name}　<small>${top.skills} 次</small></strong></div>
   <section class="so-paper so-log"><header>
    ${bp('soGroup:0',icon('clock',18)+'时间线',!s.byPlayer?'so-on':'')}
    ${bp('soGroup:1',icon('users',19)+'按角色',s.byPlayer?'so-on':'')}<span>点选记录，回看当时战况</span></header>
    <div data-scroll="soSkills-${s.byPlayer}">${s.byPlayer?grouped:actions.map(row).join('')}</div></section>`
}
function reportView(s){
 const data=book(s)
 return `<div class="so-report"><header class="so-title">${quiet('R04',icon('back',18)+'结算')}<strong>战报</strong>
   <nav>${reportNav(s)}</nav><span>${e(data.summary)}</span></header>
   ${({R05:stats,R06:replay,R07:skills})[s.id](s,data)}</div>`
}
function webResult(s){
 const data=book(s),tower=s.webTower,net=tower?s.coop:s.mode==='net'
 const rows=tower?K.towerStats(s):data.players
 const title=tower?s.won?'尖塔通关':'挑战结束':rows.some(p=>p.me&&p.won)?'对战胜利':'对战结束'
 const summary=tower?'慈悲尖塔　·　第 '+s.floor+' 层':data.summary+'　·　'+data.winner
 const table=rows.map(q=>`<div class="${q.me?'so-on':''}"><span>${q.id?face(q.id,39):''}${e(q.name)} ${q.me?'<em>我</em>':''}</span><b>${q.wins}</b><b>${q.damage}</b><b>${q.taken}</b><b>${q.heal}</b></div>`).join('')
 return `<div class="so-web ${tower?'so-tower':''}"><header>${quiet('M02',icon('back',17)+'返回')}<h1>${title}</h1>${quiet('soWebLog',icon('book',18)+'战报')}</header>
   <section class="so-paper" style="--row:${Math.min(72,Math.floor(304/rows.length))}px"><header><h2>${summary}</h2></header><div><span>角色</span><span>胜场</span><span>伤害</span><span>承伤</span><span>治疗</span></div>${table}</section>
   <footer>${quiet('M02',icon('home',18)+'返回主菜单')}${positive(net?'N01':tower?'T01':'again',icon(net?'users':'repeat',21)+(net?'返回联机大厅':'再来一局'))}</footer></div>`
}
function webLog(s){
 const rows=s.webTower?K.towerStats(s).map(q=>['第 '+s.floor+' 层',q.name+'　'+q.wins+' 胜 · '+q.damage+' 伤害 · '+q.block+' 抵挡']):
  s.fight?.records?.length?s.fight.records.map(([r,t])=>['第 '+r+' 回合',t]):book(s).frames.map(r=>[roundLabel(r),r.actions.map(a=>CAST[a.id].name+' '+a.name+'　'+a.text).join('、')||outcomeCaption(r)])
 return `<div class="so-shade"><section class="so-sheet so-web-log" role="dialog" aria-modal="true" aria-label="战报"><header><h2>战报</h2>${close()}</header>
   <div tabindex="0">${rows.reverse().map(([label,text])=>`<p><b>${e(label)}</b> ${e(text)}</p>`).join('')||'暂无战斗记录'}</div></section></div>`
}

function resetReport(s){
 Object.assign(s,{cursor:0,statSeat:0,playing:false,rate:1,timeline:false,byPlayer:false,prediction:0,tentative:0,watchLine:'',watchOver:false,cheerUntil:0})
}
function init(s,id){
 resetReport(s)
 if(id==='N02')s.code='367219'
 if(id==='N03')s.filter='2 对 2'
 if(room(id)||id==='X07'){
   s.roomDefaults=[...s.times];s.lobbyLimit=s.limit
   messages(s)
   if(['N07','N08','N09'].includes(id))openRoomDialog(s,id)
 }
 if(watching(id))seedWatch(s,id)
 if(id==='R08'){s.web=true;s.floor=16}
}
function enter(s,id){
 if(id==='N01'||id==='M02'){
   if(s.roomDefaults){s.times=s.roomDefaults;s.limit=s.lobbyLimit;s.roomDefaults=null}
   Object.assign(s,{webTower:false,swap:-1,ready:false,full:false,preview:'',meSeat:0,connectKind:''})
 }
 if(id==='B01'){
   if(s.mode!=='net')s.meSeat=0
   resetReport(s)
 }
 if(id==='R04'&&s.web)s.id='R08'
 if(id!=='R06')s.playing=false
}
function view(s,v){
 if(s.id[0]==='N')return networkView(s,v)
 if(watching(s.id))return watch(s)
 if(report(s.id))return reportView(s)
 if(s.id==='R08')return webResult(s)
}
function modal(s){
 if(s.modal==='R02'||s.modal==='R03')return watchModal(s)
 if(s.modal==='soLog')return webLog(s)
 return roomModal(s)
}
function action(s,key,val,more){
 if(key==='close'){
   if(['N07','N08','N09'].includes(s.id))s.id='N04'
   if(watching(s.id)){s.id='R01';s.tentative=0}
   return
 }
 if(s.id[0]==='N'||key==='host'){
   const done=roomAction(s,key,val,more)
   if(['N07','N08','N09'].includes(s.id)&&!s.modal)s.id='N04'
   return done
 }
 if(s.id[0]!=='R')return
 if(key==='again'&&s.mode!=='net'){
   K.go('B01',{mode:'classic',result:'win',group:K.party(s)})
   return true
 }
 if(watching(s.id))return watchAction(s,key,val)
 switch(key){
 case 'stats':
   s.stats=val
   s.statSeat=Number(more[0])||outcome(s).players.find(p=>p.id===val)?.seat
   K.go('R05');break
 case 'soWho':s.statSeat=+val;break
 case 'soPerson':{
   const {players}=outcome(s),n=players.length
   s.statSeat=players[(players.indexOf(active(s,players))+n+Number(val))%n].seat;break}
 case 'soList':s.playing=false;s.timeline=!s.timeline;break
 case 'soJump':case 'soStep':{
   const last=book(s).frames.length-1
   if(last<0)break
   s.cursor=Math.max(0,Math.min(last,(key==='soStep'?s.cursor:0)+Number(val)))
   s.playing=s.timeline=false
   if(s.id!=='R06')K.go('R06')
   break}
 case 'soSpeed':s.rate=s.rate===1?2:s.rate===2?.5:1;break
 case 'soPlay':{
   const last=book(s).frames.length-1
   if(last<1)break
   if(s.cursor===last)s.cursor=0
   s.playing=!s.playing;break}
 case 'soGroup':s.byPlayer=!!+val;break
 case 'soWebLog':s.modal='soLog';break
 default:return
 }
 return true
}
function after(s){
 capture(s)
 if(s.id==='R04'){
   const {players}=outcome(s)
   for(const scene of document.querySelectorAll('.id-R04')){
     scene.querySelectorAll('[data-do^="stats:"]').forEach((b,i)=>{
       const p=players[i]
       if(p&&players.filter(q=>q.id===p.id).length>1)b.dataset.do+=':'+p.seat
     })
   }
 }
 if(s.id==='R06'&&s.playing){
   const end=book(s).frames.length-1
   K.later(()=>{
     if(!s.playing||s.id!=='R06')return
     s.cursor=Math.min(end,s.cursor+1)
     if(s.cursor>=end)s.playing=false
   },1500/s.rate)
 }
 if(s.modal==='R03'&&!s.web&&s.cheerUntil>Date.now())K.later(()=>{},s.cheerUntil-Date.now()+15)
 if(!room(s.id))return
 if(s.modal==='soManual')document.querySelector('.so-code input')?.select()
 if(s.modal==='N09'){
   for(const el of document.querySelectorAll('.so-history'))el.scrollTop=el.scrollHeight
   document.querySelector('.so-chat input')?.focus({preventScroll:true})
 }
 if(!s.host&&s.ready&&!s.modal&&!s.members.some(p=>p.disconnected)){
   K.later(()=>{
     if(!room(s.id)||!s.ready||s.modal)return
     if(s.kind==='2v2'&&s.members.length<4){fillAI(s);note('房主添加了一名 AI');return}
     start(s)
   },6000)
 }
}
function back(s){
 if(room(s.id)){
   if(s.full)s.full=false
   else if(s.swap>=0)s.swap=-1
   else if(s.preview)s.preview=''
   else K.go('N01')
 }else if(lobby(s.id))K.go('M02')
 else if(watching(s.id)){s.id='R01';s.modal='B09'}
 else if(report(s.id))K.go('R04')
 else if(s.id==='R08')K.go('M02')
 else return
 return true
}
function key(s,k){
 if(s.id!=='R06'||s.timeline||s.modal)return
 const act={ArrowLeft:'soStep:-1',ArrowRight:'soStep:1',' ':'soPlay'}[k]
 if(act){K.action(act);return true}
}
modules.push({init,enter,view,modal,handle:action,after,back,key})
})()
