'use strict'
;(()=>{
const {icon,e}=K
// These offline snapshots never touch a live account, connection or save file.
const notice=(id,sub,title,detail,primary,back='',busy=false)=>`<div class="rx-mask"><section class="rx-card" role="dialog" aria-modal="true">
 <div class="rx-rail"><div>${icon(id,31)}</div><i></i></div>
 <div class="rx-body"><small>${sub}</small><h2>${title}</h2><p>${detail}</p>
 <div class="rx-actions">${[back,primary].filter(Boolean).map(([action,label])=>K.btn(action,label,action===primary[0]?'prime':'')).join('')}</div></div>
 ${busy?'<span class="rx-wait"></span>':''}</section></div>`
const under=content=>`<div inert style="position:absolute;inset:0">${content}</div>`
const toolbar=()=>document.querySelector('dialog[open]')
function view(s,v){
 const id=s.id
 if(id[0]!=='X')return
 const original=VARIANTS[v],room=s.roomCode
 switch(id){
 case 'X01':return under(K.menu(s))+(s.netStep==='loading'?notice('grid','角色资源','正在准备名册','正在载入角色头像与技能图。',['M02','取消'],'',true):s.netStep==='rotate'?notice('expand','显示方向','横屏体验更佳','请横放设备，或在当前方向继续。',['C01','继续'],['M02','返回']):notice('grid','角色资源','名册载入失败','部分角色图像未能载入，检查连接后重试。',['rxLoad','重试'],['M02','返回主菜单']))
 case 'X02':{
   const service=s.connectKind==='refresh',host=!!s.connectKind&&!service
   const prompt=service?'正在连接匹配服务':host?'正在创建房间':'正在加入房间'
   const reason=service?'尚未连接匹配服务':host?'房间创建失败':'与房间的连接已断开'
   const hint=service?'暂时无法刷新公开房间。你仍可回到大厅使用房间码直连。':host?'请检查网络后重试。房间模式和人数上限已经保留。':'房间已停止同步。请检查网络，重新加入或返回大厅选择其他房间。'
   const message=service?'正在刷新公开房间。':host?'正在请求新的房间码。':'房间码　'+e(room)
   return under(original('N01',s,K))+(s.netStep==='loading'?
     notice('users','联机对战',prompt,message,['N01','取消连接'],'',true):
     notice('phone','联机对战',reason,hint,['rxRetry',service?'重新连接':host?'重新建房':'重新加入'],['N01','返回大厅']))
 }
 case 'X03':{
   const restoring=s.netStep==='sync',ok=s.netStep==='ready'
   const battle=s.rewardResume?original('T08',{...s,mode:'tower',id:'T08'},K):s.snapshot&&s.fight?K.combatField(s):K.battle(s,{mode:'联机对战',phase:'正在等待同步',time:false})
   return under(battle)+notice(ok?'check':'refresh','联机对战　/　'+(ok?'已同步':'AI 托管'),ok?'席位已恢复':restoring?'正在同步战况':'连接中断',
     ok?(s.rewardResume?(s.snapshot?.id==='T13'?'你的祝福已经生效。正在等待队友完成选择。':'队伍正在领取祝福。你还未选择本层奖励。'):'已同步最新回合和有效操作。你可以接管角色了。'):restoring?'正在确认回合进度与当前决定。':'对局继续，由 AI 托管。重连后可恢复操作。',ok?['rxResume',s.rewardResume?(s.snapshot?.id==='T13'?'返回队伍':'选择祝福'):'恢复手动']:restoring?['X04','取消重连']:['rxSync','重新连接'],ok||restoring?'':['X04','放弃重连'],restoring)
 }
 case 'X04':return under(K.battle(s,{phase:'连接中断',time:false}))+notice('close','联机对战','无法恢复对局',s.expired?'房间已解散或会话已过期。':'多次重连未成功，已无法取回原席位。',['M02','返回主菜单'])
 case 'X05':return under(K.menu(s))+notice('repeat','联机对战','继续对战','有一场尚未结束的联机对战。',['rxSync','重新连接'],['M02','返回主菜单'])
 case 'X06':return s.conflict?under(K.menu(s))+notice('book','慈悲尖塔','进度已被接管','这次挑战已在其他页面打开。请到该页面继续。',['M02','返回主菜单']):
   under(original('T08',{...s,mode:'tower',id:'T08'},K))+`<div class="rx-save" role="status">${icon('tower',26)}<div>第 ${s.floor} 层存档失败<small>请检查存储空间。离开后可能无法恢复本层进度。</small></div>${K.btn('rxContinue','继续挑战','prime')}</div>`
 case 'X07':return original('N04',s,K)
 }
}
function init(s,id){
 if(!/^X/.test(id))return
 Object.assign(s,{netStep:'',web:id==='X05',roomCode:'367219',mode:id==='X06'?'tower':'net',floor:4,conflict:false})
 if(id==='X07'){
   s.members=[{id:'mightgai',me:true,host:true,nick:s.nick},K.ai('caster',1)]
   s.feedback='房间码已复制'
 }
}
function rxHandle(s,key){
 if(s.id[0]!=='X')return
 switch(key){
 case 'rxLoad':s.netStep='loading';K.later(()=>K.go('C01'),900);break
 case 'rxRetry':
  s.netStep='loading';s.netOffline=false;s.server=''
  K.later(()=>{
   s.netStep=''
   K.retryRoom(s)
  },850);break
 case 'rxSync':
  K.go('X03',{netStep:'sync',mode:'net'})
  K.later(()=>{s.netStep='ready'},1100);break
 case 'rxResume':
  if(s.snapshot){
    Object.assign(s,s.snapshot,{snapshot:null,netStep:'',rewardResume:false})
    if(s.id==='T13'){s.reward.sample=false;K.go('T13')}
  }else if(s.rewardResume)K.go('T12',{mode:'tower',coop:true,rewardResume:false})
  else K.go('B01',{mode:'net'})
  break
 case 'rxContinue':K.go('T08',{mode:'tower'});break
 default:
  if(s.id==='X07'){s.id='N04';s.mode='net'}
  if(key==='N01')s.netStep=''
  return
 }
 return true
}
function after(s){
 if(s.id==='X07'&&s.feedback){K.toast(s.feedback);s.feedback=''}
}
K.breakConnection=()=>{
 const s=K.s
 s.snapshot={id:s.id,mode:s.mode,modal:s.modal}
 s.rewardResume=s.id==='T12'||s.id==='T13'
 K.go('X03',{netStep:''})
 K.draw()
}
modules.push({init,handle:rxHandle,after,view,back(s){
 if(s.id[0]!=='X')return
 K.go(s.id==='X02'||s.id==='X07'?'N01':s.id==='X06'&&!s.conflict?'T08':'M02',{netStep:''});return true
}})
setInterval(()=>{if(K.ui.clock&&!toolbar()&&!document.hidden&&K.tickFight)K.tickFight(K.s)},1000)
})()
