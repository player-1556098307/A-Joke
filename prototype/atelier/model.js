'use strict'
;(()=>{
const me=(id,nick,host)=>({id,nick,me:true,host,ready:false,ai:false})
const ai=(id,n)=>({id,nick:'AI '+n,me:false,host:false,ai:true,ready:true})
const peer=(id,nick,host=false)=>({id,nick,me:false,host,ai:false,ready:true})
const mine=s=>me(s.char,s.nick,s.host)
K.ai=ai
K.members=s=>Array.from({length:s.kind==='2v2'?4:s.limit},(_,i)=>s.members[i]||null)
K.canStart=s=>Boolean(s.members.find(m=>m?.me)?.id)&&(!s.host||s.members.length>=(s.kind==='2v2'?4:2)&&s.members.every(m=>m?.me||m?.ai||m?.ready))
K.squad=s=>s.squad
K.guard=s=>({4:'破败王者（怒）',8:'漩涡鸣人（仙人模式）',12:'司马懿（狂）',16:s.boss2?'宙斯（幻象·二阶段）':'宙斯（幻象）'})[s.floor]||'小怪群'
K.towerStats=s=>s.squad.filter(Boolean).map((m,i)=>({...m,name:CAST[m.id]?.name||m.nick,wins:[34,27,23][i],damage:[126,97,83][i],taken:[58,45,42][i],block:[24,26,15][i],heal:[16,0,36][i]}))
K.towerTeam=s=>{
 const heroes=s.squad.filter(Boolean).map((m,i)=>{
   const id=m.id||'emiya'
   return {id,name:CAST[id].name,max:CAST[id].hp,hp:CAST[id].hp,qi:id==='caster'?5:i,self:m.me,side:m.me?'我':'友'}
 })
 const special={4:['ruined_king','破败王者',12],8:['naruto_sage','仙人鸣人',24],12:['sima_yi','司马懿',36],16:[s.boss2?'zeus_phase2':'zeus_phase1',s.boss2?'宙斯二阶段':'宙斯',50]}[s.floor]
 const bots=special?[special]:[['warden','铁盾兵',6],['sunrunner','爆破手',3],['courier','训练兵',4]].slice(0,s.floor<3?2:3)
 return heroes.concat(bots.map(([id,name,max])=>({id,name,hp:max,max,qi:0,self:false,side:'敌'})))
}
K.towerField=s=>K.combatField?.(s)||K.battle(s,{team:K.towerTeam(s),mode:'慈悲尖塔',sky:s.boss2?'eclipse':'spire'})
function init(s,id){
 const room=['N04','N05','N06','N07','N08','N09'].includes(id)
 Object.assign(s,{kind:'ffa',host:id!=='N06',ready:false,unread:2,roomCode:'521084',swap:-1,slot:0,saved:6,coop:id==='T03',gifts:[],deaths:2,boss2:false,won:true})
 if(room){
   s.limit=8
   s.members=[mine(s),peer('emiya','深海拾光'),ai('hashirama',1),peer('caster','小夜曲'),ai('minato',2)]
   if(id==='N05')s.members.push(peer('xiye','白昼'),ai('oberon',3),ai('naruto',4))
   if(!s.host){s.members[1].host=true;s.members.unshift(s.members.splice(1,1)[0])}
 }else s.members=[mine(s)]
 s.squad=[mine(s),ai('emiya',1),ai('caster',2)]
 if(id==='T02'||id==='T03')s.squad[2]=null
 if(id==='T03')s.squad[1]=peer('sakura','深海拾光')
 if(/^T(0[78]|1[1234])$/.test(id)){s.floor=id==='T14'?16:4;s.gifts=['blade_power','protect','swift']}
 if(id==='T10'){s.floor=16;s.boss2=true}
}
modules.push({init})
})()
