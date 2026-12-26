'use strict'
const $ = s => document.querySelector(s)
const root = $('#game'), screenEl = $('#screen'), home = $('#home'), overlay = $('#modal')
const labels = {ffa:'自由混战','2v2':'2 对 2',tower:'慈悲尖塔',classic:'经典对战'}
const modes = ['手动','自动出拳','半自动','全自动']
const featured = ['mightgai','emiya','hashirama','caster']
const pref = JSON.parse(localStorage.getItem('ajoke.settings') || '{}')
pref.nick ||= '玩家' + Math.floor(1000 + Math.random() * 9000)
pref.music ??= 20
pref.sound ??= 45
pref.voice ??= 55
pref.ambience ??= 18
pref.speed ||= 1
const aiDifficulty = () => pref.doom === 1 ? 'doomsday' : 'normal'
const persist = () => localStorage.setItem('ajoke.settings', JSON.stringify(pref))
const esc = t => String(t ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
const btn = (op,text,cls='',disabled=false) => `<button data-do="${esc(op)}" class="${cls}" ${disabled?'disabled':''}>${text}</button>`
const back = btn('back','← 返回','ghost')
let page = 'home', catalog, roster, selected, grade = '', showArt = false, demo = false, count = 4
let room, swap, allies = [], chat = [], limits = {}, game, ws, reconnectTimer, modal = '', timer
const loops=new Map(), lastSound=new Map()
let theme='', pressure=0, speech=null, lastLine=-Infinity
function track(key,tier=0) {
  theme=key
  pressure=tier
  const wind=['spire','zeus'].includes(key)?'hall':'breeze'
  const levels={[key]:pref.music/100,[wind]:pref.ambience/200}
  if(tier && key!=='zeus')levels[key+'_rise']=pref.music*(tier===2 ? .005 : .0025)
  for(const [name,a] of loops)a.target=levels[name]||0
  for(const [name,level] of Object.entries(levels)){
    if(!level)continue
    if(!loops.has(name)){
      const a=new Audio(name+'.mp3')
      a.loop=true
      a.volume=0
      a.target=level
      a.ambient=name===wind
      loops.set(name,a)
    }
    const a=loops.get(name)
    if(a.paused)a.play().catch(()=>{})
  }
}
// 切场和危局共用渐变，语音只压低音乐。
setInterval(()=>{
  for(const [name,a] of loops){
    const goal=a.target*(speech&&!a.ambient ? .56 : 1)
    const step=speech ? .45 : .18
    a.volume=Math.abs(goal-a.volume)<.002?goal:a.volume+(goal-a.volume)*step
    if(!a.target&&!a.volume){a.pause();loops.delete(name)}
  }
},40)
function stopVoice(){
  if(speech)speech.pause()
  speech=null
  lastLine=-Infinity
}
function line(id,cue,priority=false){
  const key=(catalog?.cast?.[id]||id)+'_'+cue
  if(!pref.voice||!catalog?.lines?.includes(key))return
  if(cue==='win'&&speech?.src.endsWith('/vo_zeus_lose.mp3'))return
  if(!priority&&(speech||performance.now()-lastLine<4000))return
  stopVoice()
  const a=speech=new Audio('vo_'+key+'.mp3')
  lastLine=performance.now()
  a.volume=pref.voice/100
  a.onended=a.onerror=()=>{if(speech===a)speech=null}
  a.play().catch(a.onerror)
}
function sound(key) {
  if (!pref.sound) return
  const now=performance.now()
  if(now-(lastSound.get(key)??-Infinity)<(key==='hit'?48:75))return
  lastSound.set(key,now)
  const a=new Audio(key+'.mp3')
  a.volume=pref.sound/100*(catalog?.volumes?.[key]??.68)
  a.play().catch(()=>{})
}
function resize(){
  const w=Math.min(1230,Math.max(960,540*innerWidth/innerHeight))
  root.style.width=w+'px'
  root.style.setProperty('--scale',Math.min(innerWidth/w,innerHeight/540))
}
addEventListener('resize',resize)
resize()
function toast(message) {
  const out=$('#toast')
  out.textContent=message
  out.hidden=false
  clearTimeout(timer)
  timer=setTimeout(()=>out.hidden=true,2800)
}
function closeDialog(){
  overlay.hidden=true
  overlay.replaceChildren()
  modal=''
}
let hold
function cancelHold(){clearTimeout(hold);hold=undefined}
function dialog(type,title,body,actions='',wide=false,lock=false){
  cancelHold()
  modal=type
  overlay.hidden=false
  overlay.innerHTML=`<article role="dialog" aria-label="${esc(title)}" class="panel dialog ${wide?'wide':''}">
    <div class="row"><h2>${esc(title)}</h2>${lock?'':btn('close','关闭','ghost')}</div>
    <div class="body">${body}</div>${actions?`<div class="buttons">${actions}</div>`:''}</article>`
}
function settings(){
  dialog('settings','设置',[
    ['music','背景音乐'],['sound','音效'],['ambience','环境'],['voice','角色语音']
  ].map(([k,label])=>`<label class="row">${label}<input data-pref="${k}" value="${pref[k]}" type="range" min="0" max="100"></label>`).join('')+
    `<label class="row">演出速度<select data-pref="speed">${[1,1.5,2].map(v=>`<option ${v===pref.speed?'selected':''} value="${v}">${v} ×</option>`).join('')}</select></label>
    <label class="row">人机难度<select data-pref="doom"><option value="0">普通</option><option value="1" ${pref.doom===1?'selected':''}>末日</option></select></label>
    <p>键盘 1、2 选择手心或手背，1、2、3 选石头、剪刀或布，空格聚气。点击角色可查看技能与状态。</p>`,btn('fullscreen','切换全屏')+btn('close','完成','gold'))
}
function view(next,content,cls=''){
  if(page==='battle')globalThis.Court3D?.exit()
  cancelHold()
  page=next
  $('#toast').hidden=true
  home.hidden=next!=='home'
  screenEl.hidden=!home.hidden
  screenEl.className=cls
  screenEl.innerHTML=content
  closeDialog()
}
async function loadHeroes(){
  if(catalog) return
  const r=await fetch('catalog.json')
  if(!r.ok) throw Error('角色资料暂时不可用')
  catalog=await r.json()
  roster=[...new Set([...featured,...Object.keys(catalog.heroes)])]
}
const hero=id=>catalog.heroes[id]
function crop(data,id){
  if(!data) return `background-image:url(face-${id}.webp);background-size:cover`
  const [sheet,x,y,cols,rows]=data
  return `background-image:url(${sheet}.webp);background-size:${cols*100}% ${rows*100}%;background-position:${100*x/(cols-1)}% ${100*y/(rows-1)}%`
}
const thumb=(id,name)=>`<i class="thumb" style="${crop(catalog.icons[id]?.[name],id)}"></i>`
function actor(id,enemy,gate=false){
  const name=gate?'mightgai_gate':enemy?enemy.sprite:hero(id)?.sprite && id
  return `<i class="sprite ${name?'':'round'}" ${name?'data-sheet="'+name+'"':''} style="background-image:url(${name || 'face-'+(enemy?.id||id)}.webp)"></i>`
}
// 只预取本场用到的手势、场地与已选角色。动作表完整解码前保留小头像。
const artReady=new Map()
function prepareArt(id){
  if(!artReady.has(id)){
    const image=new Image()
    image.src=id+'.webp'
    artReady.set(id,image.decode().then(()=>image).catch(()=>{artReady.delete(id)}))
  }
  return artReady.get(id)
}
function prepareBoard(tower,players){
  prepareArt('hands')
  if(tower||players.length>=5)prepareArt('palms')
  prepareArt(tower?'spire_nave':'sun_court')
  for(const id of players)if(hero(id)?.sprite){
    prepareArt(id)
    if(catalog.portraits?.[id]&&hero(id).skills.some(sk=>sk.limited))prepareArt(catalog.portraits[id][0])
  }
}
function details(id,profile=false){
  const h=hero(id)
  if(!h) return '<h2>请选择角色</h2><p class="muted">点击左侧角色加入队伍</p>'
  const top=`<div class="flex top"><div class="face">${actor(id)}</div><div class="fill"><h2>${esc(h.name)}</h2><p class="desc"><b>${h.grade} 级</b>　·　${esc(h.role)}</p><p class="desc">生命 ${h.hp}　/　普攻 ${h.skills[0].cost} 气</p></div>
   ${profile&&h.profile>=0?btn('profile',showArt?'技能':'立绘'):''}</div>`
  if(profile && showArt && h.profile>=0) return top+`<div class="profile"><i style="background-image:url(stand_${String(1+Math.floor(h.profile/2)).padStart(2,"0")}.webp);background-position:${h.profile%2*100}% 0"></i></div>`
  return top+`<div class="scroll"><b>技能　${String(h.skills.length).padStart(2,'0')}</b>`+h.skills.map(s=>`<div class="skillrow">${thumb(id,s.name)}
    <div class="fill"><div class="row"><strong>${esc(s.name)}</strong><small>${s.passive?'被动':(s.limited?'限定 · ':'')+s.cost+' 气'}${s.max>0&&s.max<999?'　射程 '+s.max:''}</small></div><p class="desc">${esc(s.description)}</p></div></div>`).join('')+'</div>'
}
function online(){
  count=4
  track('crossing')
  view('online',`<header>${back}<h1 style="text-align:left;margin-left:12px">联机对战</h1><label>昵称　<input id="nick" maxlength="14" value="${esc(pref.nick)}"></label></header>
    <div class="grid lobby fill"><article class="panel"><h3><b>点击模式建房</b></h3>
    <div class="row">混战人数上限 ${counter()}</div>
    <div class="flex">${btn('create:ffa','自由混战','fill')}${btn('create:2v2','2 对 2','fill')}</div><hr>
    <h3><b>房间码直连</b></h3><div class="flex"><input class="fill" id="code" maxlength="6" placeholder="6 位房间码" autocomplete="off" aria-label="房间码">${btn('join','加入','gold')}</div>
    <hr>${btn('create:tower','慈悲尖塔　·　合作建房')}</article>
    <article class="panel art"><h2>和好友一起玩</h2><p class="muted">创建房间后，把六位房间码发给好友。</p></article></div>
    <div class="notice">网页版和新版 Windows、Android 客户端可加入同一个房间。</div>`)
}
function counter(){
  return `<div class="flex">${btn('less','−')}<b id="count" style="width:28px;text-align:center">${count}</b>${btn('more','＋')}</div>`
}
async function picker(type){
  const onlineRoom=type==='room', tower=type==='tower'
  const scroll=page===type?$('.cards')?.scrollTop:0
  if(!catalog){
    view(type,'<header>'+back+'<h1>正在准备角色…</h1></header>')
    await loadHeroes()
    if(page!==type) return
  }
  const amHost=onlineRoom && room.host_peer_id===room.me
  const mine=onlineRoom && room.slots.find(s=>s.peer_id===room.me)
  if(onlineRoom)prepareBoard(room.mode==='tower',room.slots.map(s=>s.character))
  const full=onlineRoom && room.slots.length>=room.max_players
  const canStart=onlineRoom && mine?.character && (!amHost||((room.mode==='tower'||room.slots.length>=(room.mode==='2v2'?4:2))&&room.slots.every(s=>s.peer_id===room.me||s.is_ready||room.mode==='tower')))
  const top=onlineRoom?`<h1>${labels[room.mode]}　/　${room.slots.length} 人</h1>${btn('copy',room.room_code+'　·　复制')}${btn('limits','时限')}${btn('chat','聊天')}
      ${amHost?btn('add','添加 AI','',full):''}${btn(amHost?'start':'ready',amHost?'开始对战':mine?.is_ready?'取消准备':'准备','gold',!canStart)}`:
    tower?`<h1>慈悲尖塔　/　组队</h1>${localStorage.towerKey?btn('continue','继续挑战'):''}${btn('create:tower','联机建房')}${btn('online','加入房间')}`:
    `<h1>经典对战　/　选择角色</h1>${btn('demo',demo?'自由选择':'四人演练')}`
  const bottom=onlineRoom?`<div class="notice">${room.mode==='tower'?'房主选角后可开局，未选角的队友将随机分配角色。':!mine?.character?'请选择角色':amHost?'点两个座位换位，点 AI 可将其移除。':'选好角色后点击准备，等待房主开始。'}</div>`+seats(amHost):
    tower?`<div class="bar"><div class="flex fill">${[selected,...allies].map((id,i)=>btn('ally:'+i,esc(hero(id).short)+(i?'　×':'　·　我'))).join('')}${allies.length<2?btn('addAlly','＋ AI 队友'):''}</div>${btn('play','开始闯关　/　'+(1+allies.length)+' 人','gold')}</div>`:
    `<div class="row"><span>${demo?'固定阵容':'AI 对手　·　随机分配角色'}</span>${demo?'':counter()}${btn('play','开始对战　/　'+(demo?4:count+1)+' 人','gold fill',!selected)}</div>`
  const cards=(demo?featured:roster).filter(id=>!grade||hero(id).grade===grade).map(id=>{
    const h=hero(id)
    return btn('pick:'+id,`<img src="face-${id}.webp" alt="" loading="lazy"><b>${h.grade}</b><span>${esc(h.short)}<small>${esc(h.role)}</small></span>`,'portrait'+(selected===id?' chosen':''))
  }).join('')
  const keep=onlineRoom && modal && page==='room'
  const html=`<header>${back}${top}</header><div class="grid picker fill">
    <div class="panel roster"><div class="flex grades">${['','S','A','B','C'].map(g=>btn('grade:'+g,g?g+' 级':'全部',g===grade?'on':'ghost')).join('')}</div>
    <div class="cards fill">${cards}</div></div><div class="panel detail">${details(selected,true)}</div></div>${bottom}`
  if(keep) screenEl.innerHTML=html
  else view(type,html,tower || room?.mode==='tower'?'tower':'')
  $('.cards').scrollTop=scroll||0
}
function seats(host){
  let result=''
  for(let i=0;i<room.max_players;i++){
    const s=room.slots[i], h=hero(s?.character)
    const name=s && (s.peer_id===room.me?'我':s.player_name)
    const tag=s && (s.peer_id===room.host_peer_id?'房主':s.is_ai?'AI':s.is_ready?'就绪':'待定')
    const group=room.mode==='2v2'?(i<2?'甲':'乙'):i+1
    result+=btn('seat:'+i,`${group} ${h?`<img src="face-${s.character}.webp" alt="">`:''}<span>${s?esc(name)+' · '+tag:'空位'}<small>${s?esc(h?.short||'未选角色'):''}</small></span>`,swap===i?'on':'',!s||!host)
  }
  return `<div class="seats" style="--cols:${Math.min(4,room.max_players)}">${result}</div>`
}
function showLimits(){
  const host=room.me===room.host_peer_id
  const fields={gesture:'猜拳',tiebreak:'加赛',action:'行动',reaction:'招架与闪避',selection:'技能选择',reward:'尖塔祝福'}
  dialog('limits','操作时限（秒）',Object.entries(fields).map(([k,v])=>`<label class="row">${v}<input type="number" min="3" max="120" data-limit="${k}" value="${room.limits[k]}" ${host?'':'disabled'}></label>`).join(''),host?btn('saveLimits','应用到本房间','gold'):'')
}
function showChat(){
  dialog('chat','房间聊天','<div id="messages" class="scroll" style="height:224px"></div><div class="flex"><input id="text" class="fill" maxlength="100" placeholder="输入消息">'+btn('send','发送','gold')+'</div>')
  updateChat()
  $('#text').focus()
}
function updateChat(){
  const box=$('#messages')
  if(!box) return
  box.innerHTML=chat.map(m=>`<p class="log">${esc(m)}</p>`).join('')
  box.scrollTop=box.scrollHeight
}


const hands=['','石头','剪刀','布','手心','手背']
const player=id=>game?.players.find(p=>p.id===Number(id))
const who=id=>player(id)?.label || '玩家'+(Number(id)+1)
let logs=[], aim=null, choice=null, decision=null, reward=null, pending=false, frame={}, deadline=0
function log(msg){
  logs.push(msg)
  if(logs.length>220)logs.shift()
  if(modal==='logs')showLogs()
}
function showLogs(){
  dialog('logs','对战记录',logs.slice().reverse().map(m=>`<div class="log">${esc(m)}</div>`).join('')||'等待开局','',true)
}
function claimCheckpoint(data){
  if(!data.save||!data.save_owner)return
  localStorage.towerOwner=data.save_owner
  localStorage.towerKey=data.save
}
function finishCheckpoint(data){
  if(data.save_error||!game.save||game.save!==localStorage.towerKey||game.save_owner!==localStorage.towerOwner)return
  delete localStorage.towerKey
  delete localStorage.towerOwner
}
function enterBattle(data){
  if(data.token)sessionStorage.ajokeResume=JSON.stringify(data)
  claimCheckpoint(data)
  game={...data,players:[],floor:1,order:[],buffs:[]}
  logs=[];frame={};pending=false;aim=decision=reward=null
  view('battle',`<header><div class="rounds"><div class="badge">第 <b id="round">01</b> 回合</div><div class="tag"><span id="location"></span> · <span id="living"></span></div></div>
    <div class="turn"><strong id="phase">对战准备中</strong><span id="clock"></span></div>
    <div class="fill"></div>${btn('speed',pref.speed+'×','circle')}${btn('logs','☷','circle')}${btn('menu','☰','circle')}</header>
    <canvas hidden id="world"></canvas><canvas hidden id="mist"></canvas><div id="field"></div><div id="battle-call" role="status"></div><div id="controls"></div>`,'arena')
  globalThis.Court3D?.enter($('#world'),$('#mist'),game.mode==='tower',catalog?.rig)
  track(data.mode==='tower'?'spire':'arena')
}
const titlePhase=['准备中','手心手背','黑白配结算中','选择你的手势','结算中','加赛出拳','加赛结算中','准备阶段','行动阶段','技能结算','离场判定','结束阶段','回合结束','对战结束']
function phase(text){if($('#phase'))$('#phase').textContent=text}
function sameDecision(d){
  return modal==='decision' && decision && !pending && decision.ticket===d.ticket && decision.kind===d.kind
}
function updateFrame(d) {
  if(!game||page!=='battle')return
  cancelHold()
  if(frame.round!==d.round)log(`第 ${d.round} 回合`)
  const keep=sameDecision(d)
  frame=d
  if(!keep){
    pending=false;aim=decision=null
    if(['confirm','decision','inspect','controls','choose'].includes(modal))closeDialog()
  }
  // 选奖期重连还会补发上一场的终局帧。只更新战场，倒计时归当前手牌。
  if(!game.choosingRewards)deadline=performance.now()+d.remaining*1000
  if(d.players){
    game.players=d.players
    const living=d.players.filter(p=>p.alive)
    const boss=living.find(p=>p.is_zeus_boss||p.is_zeus_phase2)
    const key=boss?.is_zeus_phase2?'zeus':game.mode==='tower'?'spire':'arena'
    const danger=living.some(p=>p.is_zeus_boss||p.hp<=p.max_hp*.3)
    const tier=danger?2:living.length<=2||d.round>4?1:0
    const stage=boss?.is_zeus_phase2?'phase':boss?'intro':''
    if(stage&&!game.choosingRewards&&game.bossStage!==stage)line('zeus',stage,true)
    game.bossStage=stage
    if(!game.choosingRewards&&(key!==theme||tier!==pressure))track(key,tier)
    if(!game.greeted&&d.round===1&&player(game.seat)?.hero){
      game.greeted=true
      line(player(game.seat).hero,'intro')
    }
    game.order=d.seats??d.players.filter(p=>p.alive).map(p=>p.id)
    if(!game.initial)game.initial=d.players.length
    drawField()
  }
  $('#round').textContent=String(d.round).padStart(2,'0')
  $('#location').textContent=game.mode==='tower'?'尖塔 · 第 '+game.floor+' 层':labels[game.mode]
  if(game.choosingRewards)phase(reward?'选择祝福':'等待队友选择祝福')
  else if(!keep)controls()
}
// 每个状态在图形和详情间共享顺序、来源和数值。空库存不会显示为敌方标记。
const sourceName=id=>id==null||id<0?'来源未知':(id+1)+' 号 '+(id===game.seat?'我':player(id)?.name||'')
function statusList(p,details=false){
  const list=[],db=catalog?.conditions
  if(!db)return list
  for(const rule of db.items){
    const v=p[rule.web]
    if(!v||Array.isArray(v)&&!v.length)continue
    let {icon,tone,label,effect}=rule,n=0
    switch(rule.value){
      case 'owners':
        n=v.length>1?v.length:0
        label=details?(icon?'【解】':'飞雷神标记')+'　来自 '+v.map(sourceName).join('、'):label+(n?'×'+n:'')
        break
      case 'turns':n=v;label+=' · 剩 '+n+' 回合';break
      case 'count':n=v;label+='×'+n;break
      case 'glory':n=v;label+=p.glory_unlocked?' · 已解锁':' · '+n+'/4';break
      case 'shield':
        if(v<0){tone='gold';label=db.singleShield.label;effect=db.singleShield.effect}
        else{n=v;label+='×'+n}
        break
      case 'once':n=1;break
      case 'double':n=2;break
      case 'delayed':n=v[0].trigger_in;label+='　'+v.map(h=>h.damage+' 伤 · '+h.trigger_in+' 回合后 · '+sourceName(h.attacker_id)).join('、');break
      case 'phase':n=v;label+=' · 第 '+v+' 阶段';break
      case 'copy':label+=' · '+(catalog.skills?.[v]||String(v).split('/').pop().split('.')[0]);break
    }
    list.push([icon,db.colors[tone],n,label,effect])
  }
  return list
}
function sigil(icon,tint,n,width){
  const {columns,rows}=catalog.conditions
  return `<i style="--b:${width}px;--t:${tint};--sx:${icon%columns*100/(columns-1)}%;--sy:${Math.floor(icon/columns)*100/(rows-1)}%"><u></u>${n>0?'<b>'+Number(n)+'</b>':''}</i>`
}
function flags(p,detailed=false,list=statusList(p,detailed)){
  const names=list.map(s=>s[3])
  if(p.ftg_marks)names.push('飞雷神余量×'+p.ftg_marks)
  return names.join(detailed?'\n':' ')
}
function sigils(p,space=116,list=statusList(p)){
  const cells=[]
  let free=space
  for(const [icon,tint,n] of list.slice(0,3)){
    const width=n>0?29+8*String(n).length:26
    const extra=list.length-cells.length-1
    if(width+(extra?20+8*String(extra).length:0)>free)break
    cells.push(sigil(icon,tint,n,width))
    free-=width+2
  }
  const left=list.length-cells.length
  return cells.join('')+(left?`<small>+${left}</small>`:'')
}
function badgeSpace(layout,i,room){
  const [x,y,w]=layout[i], side=x<.5?-1:1, edge=x*room+side*Math.max(34,w*.34)
  const top=y*540-w+1
  let space=Math.min(116,side<0?edge-4:room-edge-4)
  for(const [cx,cy,cw] of layout){
    const d=(cx*room-edge)*side
    if(d>0&&cy*540>top&&cy*540-cw-42<top+26)space=Math.min(space,d-cw*.44)
  }
  return space
}
function meter(p,hp=p.hp){
  const ratio=Math.max(0,Math.min(100,100*hp/p.max_hp))
  return `<i class="meter" style="--hp:${ratio}%;--step:${p.max_hp>23?100:100/p.max_hp}%"></i><span>${Number(hp)}/${Number(p.max_hp)}</span>`
}
function holdHealth(p,amount,ms){
  if(!p||amount==null||!globalThis.Court3D?.enabled||amount>=p.hp)return
  const match=game, shown=game.heldHP??=new Map()
  if(!shown.has(p.id))shown.set(p.id,p.hp)
  setTimeout(()=>{
    if(game!==match||page!=='battle'||game.heldHP!==shown||match.ending)return
    const hp=player(p.id)?.hp
    if(hp>=amount||amount<=0)shown.delete(p.id)
    else shown.set(p.id,amount)
    drawField()
  },ms/pref.speed)
}

// 减员补位期间让名牌绕开眼部。保留按钮落点和人物轨迹，按一帧一次批量读取位置。
function fitLabels(field,nodes=[...field.querySelectorAll('.unit')]){
  const area=field.getBoundingClientRect(), scale=area.height/540
  if(!scale)return
  const busy=nodes.map(n=>{
    const r=n.querySelector('.sprite').getBoundingClientRect()
    return [r.left+r.width*.37,r.top+r.height*.22,r.right-r.width*.37,r.top+r.height*.35]
  })
  const buttons=nodes.map(n=>n.getBoundingClientRect())
  const groups=nodes.flatMap((n,index)=>['.state,.intent:not(:empty)','.flags:not(:empty)'].map((selector,rank)=>{
    const items=[...n.querySelectorAll(selector)]
    const boxes=items.map(el=>{
      const b=el.getBoundingClientRect(), x=el.hx||0, y=el.hy||0
      return [b.left-x,b.top-y,b.right-x,b.bottom-y]
    })
    return {index,items,boxes,edge:Math.abs(parseFloat(n.style.left)-50)-rank*100}
  })).sort((a,b)=>b.edge-a.edge)
  for(const {index,items,boxes} of groups){
    if(!items.length)continue
    const n=items[0]
    let x=0,y=0
    const clear=([l,t,r,b])=>{
      l+=x;r+=x;t+=y;b+=y
      if(l<area.left||r>area.right||t<area.top+59*scale||b>area.bottom-132*scale)return false
      if(busy.some(([L,T,R,B])=>l<R&&r>L&&t<B&&b>T))return false
      const cx=(l+r)/2,cy=(t+b)/2
      return !buttons.some((q,i)=>i!==index&&cx>q.left-3&&cx<q.right+3&&cy>q.top-3&&cy<q.bottom+q.height*.075)
    }
    for(let j=0;j<=48;j++){
      const d=Math.ceil(j/8)*5*scale, a=(j-1)*Math.PI/4
      x=Math.round(.5*(n.hx||0)+d*Math.sin(a));y=Math.round(.5*(n.hy||0)-d*Math.cos(a))
      if(boxes.every(clear))break
      x=y=0
    }
    for(const [l,t,r,b] of boxes)busy.push([l+x,t+y,r+x,b+y])
    for(const el of items)if((el.hx||0)!==x||(el.hy||0)!==y){
      el.hx=x;el.hy=y
      el.style.transform=x||y?`translate(${x/scale}px,${y/scale}px)`:''
    }
  }
}
function trackLabels(field){
  if(!field.isConnected)return
  const units=[...field.querySelectorAll('.unit')]
  if(units.some(n=>n.shift&&['running','paused'].includes(n.shift.playState))){
    fitLabels(field,units)
    field.follow=requestAnimationFrame(()=>trackLabels(field))
  }else{
    field.follow=0
    for(const el of field.querySelectorAll('.state,.intent,.flags')){
      el.hx=el.hy=0
      el.style.transform=''
    }
  }
}
function drawField(blink=false){
  if(game.ending)return
  const visible=p=>p?.alive||game.heldHP?.has(p?.id)
  const live=game.players.filter(visible)
  const eligible=live.filter(p=>p.alive&&!p.paralyze).length
  const tower=game.mode==='tower'
  const opening=live.length>=game.initial
  const court=tower?(opening?'spire_nave':'spire_eclipse'):opening?'sun_court':live.length<=2?'stellar_court':'dusk_court'
  screenEl.style.setProperty('--court',`url(${court}.webp)`)
  screenEl.dataset.stage=court
  globalThis.Court3D?.setStage(court)
  $('#living').textContent=live.length+' 人存活'
  const holding=live.some(p=>!p.alive)
  const order=(holding&&game.lastSeats||game.order).filter(id=>visible(player(id)))
  for(const p of live)if(!order.includes(p.id))order.push(p.id)
  const start=order.indexOf(game.seat)
  if(start>0)order.push(...order.splice(0,start))
  if(!holding)game.lastSeats=order
  const n=order.length
  const layout=catalog.seats[n]
  const field=$('#field')
  const roomWidth=field.clientWidth
  for(const el of [...field.children])if(el.id&&!order.includes(+el.dataset.id)){
    const falling=el.querySelector('.sprite')
    if(falling)falling.motion={name:'fall',start:performance.now(),speed:pref.speed}
    el.id=''
    el.disabled=true
    el.className='departing'
    if(el.animate)el.animate([{opacity:1},{opacity:0,translate:'0 22px'}],{duration:410/pref.speed,fill:'forwards'}).finished.then(()=>el.remove())
    else el.remove()
  }
  order.forEach((id,i)=>{
    const p=player(id),[x,y,width]=layout[i],mine=id===game.seat
    let node=$('#p'+id)
    if(!node){
      node=document.createElement('button')
      node.id='p'+id;node.dataset.id=id;node.dataset.do='unit:'+id
      node.innerHTML='<div class="state"></div><div class="intent"></div><div class="flags"></div>'
      node.addEventListener('pointerenter',()=>{
        const me=$('#p'+game.seat)
        if(me && aim?.targets.includes(id))face(me,me,node)
      })
      node.addEventListener('pointerleave',()=>{
        if(aim)$('#p'+game.seat)?.style.removeProperty('--flip')
      })
      field.append(node)
    }
    node.disabled=!p.alive
    const ally=p.team && p.team===player(game.seat)?.team
    const oldX=parseFloat(node.style.left)/100,oldY=parseFloat(node.style.top)/100
    const body=node.querySelector('.sprite')
    if(aim||blink)node.shift?.cancel()
    else if(body?.animate&&Number.isFinite(oldX)&&(Math.abs(x-oldX)+Math.abs(y-oldY))>.001&&!matchMedia('(prefers-reduced-motion: reduce)').matches){
      // 名牌与热区立即指向真实落点，只有人物沿弧线补位。
      node.shift?.cancel()
      if(!field.follow)field.follow=requestAnimationFrame(()=>trackLabels(field))
      const dx=(oldX-x)*roomWidth,dy=(y-oldY)*540
      const side=Math.sign(.5-x),outer=Math.abs(dy)>75&&Math.min((.5-oldX)*side,Math.abs(.5-x))>.17
      const near=layout.find(([a,b])=>b>.58&&(.5-a)*side>.25)?.[0]??x
      const via=(near-x)*roomWidth+side*(80+width*.25)
      const k=(x,y)=>({left:'calc(50% + '+x+'px)',bottom:y-2+'px'})
      const turn=outer?[{...k(via,dy*.82),offset:.18},{...k(via,dy*.18),offset:.82}]:
        n===6&&dy>130&&Math.abs(dx)>roomWidth*.15?[{...k(side*105,dy-6),offset:.35},{...k(side*105,dy*.16),offset:.84}]:
        [k(dx*.5,dy*.5+((n===6&&y<.5||n===3)?19:-23))]
      node.shift=body.animate([k(dx,dy),...turn,k(0,0)],{duration:460/pref.speed,easing:'ease-in-out'})
    }
    const active=frame.kind==='action'&&frame.winner_id===id
    const target=aim?.targets.includes(id)
    node.className='unit'+(mine?' mine':ally?' ally':'')+(aim?(target?' target':' dim'):'')+(active?' active':'')+(x<.5?' left':'')
    node.style.cssText=`left:${x*100}%;top:${y*100}%;--w:${width}px;--idle:${x>.5?-1:1}`
    const identity=p.hero+p.char_id+(p.gate_count>=8)
    if(node.dataset.identity!==identity){
      node.querySelector('.sprite')?.remove()
      node.dataset.identity=identity
      const enemy=catalog.enemies[p.char_id]
      const gate=p.hero==='mightgai'&&p.gate_count>=8
      const art=actor(p.hero,enemy,gate)
      if(hero(p.hero)?.sprite){
        node.insertAdjacentHTML('afterbegin',actor('',{id:p.hero}))
        prepareArt(gate?'mightgai_gate':p.hero).then(image=>{
          if(image&&node.dataset.identity===identity)node.querySelector('.sprite').outerHTML=art
        })
      }else node.insertAdjacentHTML('afterbegin',art)
    }
    const badge=mine?'我':p.team?(ally?'友':'敌'):''
    const list=statusList(p,true), status=flags(p,true,list)
    const shown=game.heldHP?.get(id)??p.hp
    node.title=p.name+' · '+p.label+' '+status
    node.setAttribute('aria-label',p.label+'，生命 '+shown+'/'+p.max_hp+'，'+p.energy+' 气，'+status)
    const bar=node.querySelector('.state')
    bar.classList.toggle('critical',shown<=p.max_hp*.25)
    bar.classList.toggle('charged',p.energy>0)
    bar.innerHTML=`<strong>${badge?'<em>'+esc(badge)+'</em>':''}${esc(p.label)}</strong><b>${Number(p.energy)} 气</b><div class="life">${meter(p,shown)}</div>`
    const voters=frame.kind==='tiebreak'?frame.candidates:frame.participants
    const advancing=(frame.kind==='tiebreak'||frame.kind==='gesture'&&voters?.length<eligible)&&voters?.includes(id)
    node.classList.toggle('advancing',!!advancing)
    const decided=frame.decided?.includes(id)
    node.querySelector('.intent').textContent=aim?(target?'可选':''):active?'行动':advancing?(decided?'晋级·已选':'晋级出拳'):decided?'已选':''
    const state=node.querySelector('.flags')
    state.innerHTML=sigils(p,badgeSpace(layout,i,roomWidth),list)
    state.title=status
  })
  const health=$('.hud .health'),me=player(game.seat)
  if(health&&me)health.innerHTML=meter(me,game.heldHP?.get(me.id)??me.hp)
}
function face(element,source,target){
  const dx=target && parseFloat(target.style.left)-parseFloat(source.style.left)
  if(dx)element.style.setProperty('--flip',Math.sign(dx))
  else element.style.removeProperty('--flip')
}
function animate(id,key,targetId=id){
  const sprite=$('#p'+id+' .sprite')
  if(!sprite)return
  if(sprite.classList?.contains('round')){
    if(sprite.animate&&!matchMedia('(prefers-reduced-motion: reduce)').matches){
      const hit=key==='hit'
      sprite.animate([{}, {scale:hit?'.91':'1.09',translate:hit?'-50% 7px':'-50% -10px',filter:'brightness(1.6)'},{}],{duration:(hit?260:485)/pref.speed})
    }
    return
  }
  const move=catalog.moves[key]||[0]
  sprite.motion={name:key,start:performance.now(),speed:pref.speed}
  clearTimeout(sprite.step)
  // 站位负责待机方向，出招时只在精灵上临时覆盖。换位时读取落点，避免追着过渡帧转身。
  face(sprite,sprite.parentElement,$('#p'+targetId))
  if(sprite.animate && !matchMedia('(prefers-reduced-motion: reduce)').matches){
    const dir=Number(sprite.style.getPropertyValue('--flip'))||1
    const distance=(key==='attack'?26:key==='cast'?15:key==='hit'?-11:key==='evade'?-26:0)*dir
    if(key==='rush'&&targetId!==id){
      const other=$('#p'+targetId)
      if(other){
        const source=sprite.parentElement
        const x=(other.offsetLeft-source.offsetLeft)*.76,y=(other.offsetTop-source.offsetTop)*.76
        const near='calc(-50% + '+x+'px) '+y+'px'
        sprite.animate([{translate:'-50% 0'},{translate:'-50% 0',offset:.27},{translate:near,offset:.56},{translate:near,offset:.65},{translate:'-50% 0'}],{duration:630/pref.speed,easing:'ease-in-out'})
      }
    }else if(distance)sprite.animate([{translate:'-50% 0'},{translate:'calc(-50% - '+distance*.18+'px) 2px',offset:.16},{translate:'calc(-50% + '+distance+'px) -3px',offset:.45},{translate:'-50% 0'}],{duration:435/pref.speed,easing:'ease-out'})
  }
  let at=0
  function next(){
    const n=move[at++]||0
    sprite.style.backgroundPosition=(n%4)*100/3+'% '+(n<4?0:100)+'%'
    if(at<move.length)sprite.step=setTimeout(next,67/pref.speed)
    else sprite.style.removeProperty('--flip')
  }
  next()
}
function float(id,content,slot=0){
  const el=$('#p'+id)
  if(!el)return
  el.querySelector('.reveal[data-slot="'+slot+'"]')?.remove()
  const item=document.createElement('div')
  item.className='reveal'
  item.dataset.slot=slot
  item.style.top=(35+slot%3*23)+'px'
  item.innerHTML=content
  el.append(item)
  setTimeout(()=>item.remove(),1050)
}
function palmArt(i){
  const wide=i>=4
  return `<i class="handpic" style="background-image:url(${wide?'palms':'hands'}.webp);background-size:${wide?200:300}% 100%;background-position:${wide?(i-4)*100:(i-1)*50}% 0"></i>`
}
function reveal(d,palm){
  const result=palm?d:d.result
  const ids=result.winners
  const names=ids.map(who).join('、')
  for(const [id,g] of Object.entries(palm?d.choices:d.gestures)){
    if(!palm && (g<1||g>3))continue
    float(id,palmArt(palm?(g?4:5):g)+(!palm&&ids.includes(+id)?'<label>胜出</label>':''))
  }
  if(palm&&ids.length===1)battleCall(names+' 单独晋级')
  sound((palm?d.draw:result.is_draw)?'draw':'reveal')
  log(palm?(d.draw?'黑白配平局，重新选择':names+(ids.length===1?' 单独晋级，无需出拳':' 晋级猜拳')):result.is_draw?'平局，重新出拳':names+(ids.length>1?' 进入加赛':' 获得行动权'))
}
function skillCue(logs){
  const {effect_type,skill_name}=logs[0]
  if(logs.some(e=>e.result?.knockdown_turns>0&&!e.result.counter_immune))return 'knockdown'
  if(effect_type===4)return 'heal'
  if(effect_type===1||effect_type===7)return 'shield'
  if(!skill_name||skill_name==='普攻')return 'attack'
  return catalog?.elements?.[skill_name]||'skill'
}
function defense(res){
  if(res.invincible)return '无敌'
  if(res.immune_next_attack)return '免伤'
  if(res.clone_destroyed)return '分身挡伤'
  if(res.counter_stance_triggered||res.uchiha_counter_triggered)return '招架'
  if(res.shield_absorbed||res.shield_blocked)return '护盾'
  return '抵挡'
}
function battleCall(text,caster,name){
  const el=$('#battle-call')
  if(!el)return
  const actor=caster?.hero
  clearTimeout(el.hideTimer)
  el.textContent=text
  if(actor&&catalog.icons?.[actor]?.[name]&&(catalog.limited?.includes(name)||name==='八门遁甲')){
    const [headline,destination]=text.split(' → ')
    el.innerHTML=thumb(actor,name)+'<span>'+esc(headline)+(destination?'<br>→ '+esc(destination):'')+'</span>'
    const id=actor==='mightgai'&&caster.gate_count>=8?'mightgai_gate':actor
    const kind=catalog.signatures?.[name]||catalog.elements?.[name]
    globalThis.Court3D?.signature(actor,catalog.labels?.[name]||name,catalog.portraits?.[id],catalog.colors?.[kind]||'#f39646',pref.speed)
  }
  el.hideTimer=setTimeout(()=>el.textContent='',1250/pref.speed)
}
function cueHit(source,target,kind,name,slot,damage,remaining,primary,rush=false){
  const hit=(catalog.impact||380)/1000, lag=slot*(catalog.interval||118)/1000
  const shot=globalThis.Court3D?.cast(source,target.id,kind,pref.speed,hit,lag,{primary,rush,name,round:frame.round,heavy:catalog.heavy?.includes(name)})
  const ms=(hit+lag)*1000
  if(damage>0){
    holdHealth(target,remaining,ms)
    if(shot&&remaining<=0)(game.strikes??=new Map()).set(target.id,shot)
  }
  return ms
}
function effect(d){
  const p=player(d.player_id)
  if(d.type==='skill'){
    const counts=new Map(), match=game, impact=catalog.impact||380, dFloor=game.floor, revision=game.rewind
    const first=d.logs[0],stopped=new Set()
    const takingDamage=new Set(d.logs.filter(e=>e.result?.damage_dealt!=null).map(e=>e.target_id))
    let close=false,primary=true
    if(first){
      sound(skillCue(d.logs))
      if(player(first.attacker_id)?.is_zeus_boss&&first.skill_name==='神罚')line('zeus','cast')
      else if(first.attacker_id===game.seat&&first.skill_name&&first.skill_name!=='普攻')line(player(game.seat)?.hero,'cast')
      if(first.skill_name==='漂泊九尾')return
      const hit=d.logs.find(e=>e.attacker_id===first.attacker_id && e.target_id!==first.attacker_id && player(e.target_id))
      close=catalog.rush?.includes(first.skill_name)||(first.skill_name==='螺旋丸'&&player(first.attacker_id)?.hero==='minato')
      animate(first.attacker_id,!first.skill_name||first.skill_name==='普攻'?'attack':close?'rush':'cast',hit?.target_id)
      const victims=new Set(d.logs.filter(e=>e.target_id!==first.attacker_id).map(e=>e.target_id))
      const suffix=victims.size>1?' · '+victims.size+' 人':hit?' → '+who(hit.target_id):''
      battleCall(who(first.attacker_id)+' · '+(catalog.labels?.[first.skill_name]||first.skill_name||'普攻')+suffix,player(first.attacker_id),first.skill_name)
    }
    for(const e of d.logs){
      const dmg=e.result?.damage_dealt||0
      const target=player(e.target_id)
      if(target && e.result){
        if(e.result.ftg_removed)target.ftg_marked_by=[]
        const shield=e.result.remaining_shield??e.result.total_shield??(e.effect_type===1?e.result.shield_value:null)
        if(shield!=null)target.shield=shield
        else if(e.result.shield_gained)target.shield+=e.result.shield_gained
      }
      log(`${who(e.attacker_id)} 使用 ${e.skill_name||'技能'} → ${e.result?.summon_name||who(e.target_id)}${e.result?.counter_immune?'　免疫控制':dmg?'　−'+Number(dmg):''}`)
      const r=e.result||{},id=e.target_id
      const slot=counts.get(id)||0
      const damage='damage_dealt' in r
      if(!target||stopped.has(id)||!damage&&(slot||takingDamage.has(id)))continue
      counts.set(id,slot+1)
      const family=e.skill_name==='飞雷神'?'seal':e.effect_type===4?'heal':e.effect_type===7?'clone':e.effect_type===1?'shield':catalog.signatures?.[e.skill_name]||catalog.elements?.[e.skill_name]||'strike'
      const kind=damage&&!dmg?'ward':family
      const ms=cueHit(e.attacker_id,target,kind,e.skill_name,slot,dmg,r.remaining_hp,primary,close)
      primary=false
      target.hp=r.remaining_hp??target.hp
      if(dmg>0&&target.hp<=0)stopped.add(id)
      const caption=dmg?'−'+Number(dmg):damage?defense(r):family==='heal'?'+'+Number(r.heal_amount||0):family==='shield'?'护盾':family==='clone'?'分身':''
      if(caption){
        setTimeout(()=>{
          if(game!==match||game.ending||page!=='battle'||game.floor!==dFloor||game.rewind!==revision)return
          animate(id,dmg?'hit':family==='heal'?'pose':'guard')
          float(id,'<label>'+caption+'</label>',slot)
        },ms/pref.speed)
      }
    }
    drawField()
    if(d.logs.some(e=>e.result?.damage_dealt>0)){
      const battle=game
      setTimeout(()=>{if(game===battle&&page==='battle')sound('hit')},impact/pref.speed)
    }
  }else if((d.type==='charge'||d.type==='hp_payment') && p){
    p.energy=d.energy
    if(d.type==='hp_payment')p.hp=d.hp
    drawField()
    if(p.id===game.seat)controls()
  }else if(d.type==='gather' && p){
    globalThis.Court3D?.cast(p.id,p.id,'charge',pref.speed,0)
    log(p.label+' 聚气');animate(p.id,'charge');sound('charge')
    float(p.id,'<label>聚气</label>')
  }else if(d.type==='eliminated' && p){
    if(p.is_zeus_phase2)line('zeus','lose',true)
    p.alive=false
    const strike=game.strikes?.get(p.id)
    if(strike){
      const caster=player(strike.source)
      strike.out=!!caster&&game.players.every(q=>!q.alive||q===caster||caster.team&&caster.team===q.team)
    }
    log(p.label+' 离场');sound('eliminate');drawField()
    if(game.initial>2)sound('transition')
  }else if(d.type==='ftg_mark_applied'||d.type==='jiedu_applied'){
    const target=player(d.target_id)
    if(!target)return
    const ids=target[d.type==='jiedu_applied'?'jiedu_by':'ftg_marked_by']??=[]
    if(!ids.includes(d.attacker_id))ids.push(d.attacker_id)
    drawField()
  }else if(d.type==='ftg_swap'||d.type==='ftg_dodge'){
    const swap=d.type==='ftg_swap'
    for(const id of swap?[d.swapper_id,d.swapped_id]:[d.player_id]){
      globalThis.Court3D?.cast(id,id,'blink',pref.speed,0)
      animate(id,'evade')
      float(id,swap?'<label>换位</label>':'<label>闪避</label>')
    }
    const target=player(swap?d.swapped_id:d.attacker_id)
    if(target?.ftg_marked_by)target.ftg_marked_by=target.ftg_marked_by.filter(id=>id!==(swap?d.swapper_id:d.player_id))
    if(swap)game.order=game.order.map(id=>id===d.swapper_id?d.swapped_id:id===d.swapped_id?d.swapper_id:id)
    drawField(swap);sound(swap?'teleport':'dodge')
  }else if(d.type==='counter_triggered'){
    globalThis.Court3D?.cast(d.target_id,d.attacker_id,'flash',pref.speed,.24)
    float(d.target_id,'<label>招架</label>')
    const attacker=player(d.attacker_id)
    if(attacker && d.attacker_hp!=null)attacker.hp=d.attacker_hp
    sound('shield')
  }else if((d.type==='burn_damage'||d.type==='delayed_damage') && p){
    p.hp=d.hp
    if(d.damage>0){sound('hit');float(p.id,'<label>−'+Number(d.damage)+'</label>')}
    drawField()
  }else if(d.type==='phantom_evade'){
    globalThis.Court3D?.cast(d.player_id,d.player_id,'blink',pref.speed,0)
    animate(d.player_id,'evade');float(d.player_id,'<label>幻影闪避</label>')
  }else if(d.type==='nine_tails_attack'){
    globalThis.Court3D?.darken()
    animate(d.player_id,'cast')
    const match=game, floor=game.floor, revision=game.rewind
    battleCall('九尾 · '+['','咆哮','大爪','尾兽玉'][d.stage]+' · '+d.target_ids.length+' 人',p,d.stage===1?'漂泊九尾':'')
    for(const id of d.target_ids){
      const target=player(id), hp=d.hp_updates?.[id]
      if(!target||hp==null)continue
      const loss=target.hp-hp
      cueHit(d.player_id,target,['','ember','phase','nova'][d.stage],'漂泊九尾',0,loss,hp,id===d.target_ids[0])
      target.hp=hp
      if(loss>0)setTimeout(()=>{
        if(game!==match||game.ending||page!=='battle'||game.floor!==floor||game.rewind!==revision)return
        animate(id,'hit')
        float(id,'<label>−'+Number(loss.toFixed(2))+'</label>')
      },(catalog.impact||380)/pref.speed)
    }
    drawField()
  }else if(d.type==='tiebreak_winner'){
    log(who(d.player_id)+' 加赛胜出')
  }else if(d.type==='tower_blessing_triggered'){
    if(['免死金牌','涅槃'].includes(d.blessing_name))game.strikes?.delete(d.player_id)
    if(['免死金牌','涅槃'].includes(d.blessing_name))sound('revive')
    if(p && d.blessing_name==='免死金牌')p.immortal_medal=false
    if(p && d.blessing_name==='涅槃')p.niepan_active=false
    log(who(d.player_id)+' 发动 '+d.blessing_name)
  }else if((d.type==='gate_changed'||d.type==='eighth_gate')&&p){
    p.gate_count=d.gate_count??8
    if(d.type==='eighth_gate'){
      sound('gate')
      battleCall(who(p.id)+' · 八门遁甲',p,'八门遁甲')
      globalThis.Court3D?.cast(p.id,p.id,'comet',pref.speed,0)
    }
    drawField()
  }else if(d.type==='skill_unlocked'&&d.player_id===game.seat)sound('charged')
  else{
    if(d.type==='backtrack_performed'){
      game.rewind=(game.rewind||0)+1
      game.heldHP=null;game.strikes=null
      globalThis.Court3D?.rewind()
      battleCall('回溯 · 恢复上轮战况')
    }
    if(d.type==='curtain')globalThis.Court3D?.darken()
    if(d.type==='sword_forge_used'||d.type==='dream_end_used')globalThis.Court3D?.cast(d.caster_id,d.target_id,'charge',pref.speed)
    const cue={backtrack_performed:'rewind',bell_gained:'bell',invincible:'gate',
      burning:'roar',berserker:'roar',pilgrimage_shield_gained:'shield'}[d.type]
    if(cue)sound(cue)
  }
}
function portraitFace(p){
  const crop=catalog.portraits?.[p.gate_count>=8?'mightgai_gate':p.hero]
  let paint='background-image:url(face-'+p.hero+'.webp);background-size:cover'
  if(crop){
    const [file,x,y,span]=crop, side=span*1.13
    const coord=x=>Math.max(0,Math.min(100,100*x/(1-side)))+'%'
    paint='background-image:url('+file+'.webp);background-size:'+(100/side)+'% auto;background-position:'+coord(x-.55*side)+' '+coord(y-.31*side)
  }
  return '<i class="portrait-face" style="'+paint+'"></i>'
}
function controls(){
  const m=player(game.seat)
  if(!m||page!=='battle')return
  const k=frame.kind
  const due=(k==='tiebreak'?frame.candidates:frame.participants)?.includes(m.id)&&!frame.decided?.includes(m.id)
  const mine=frame.winner_id===m.id
  let message=titlePhase[frame.phase], buttons='', hint=''
  if(aim){
    message='选择目标 · '+aim.name
    buttons=btn('cancel','取消选择','gold')
    hint='点击场上高亮角色'
  }else if(['palm','gesture','tiebreak'].includes(k)){
    const palm=k==='palm'
    if(!due||pending) message=palm?'等待其他玩家选择':'等待其他玩家出拳'
    else if(m.control||m.delegated) message=palm?'手心手背 · 自动选择':'自动出拳中'
    else{
      message=palm?'手心手背 · 请选择':k==='tiebreak'?'加赛 · 请出拳':'选择手势'
      hint=palm?'人数少的一方晋级，平分或全同则重选':'石头胜剪刀　·　剪刀胜布　·　布胜石头'
      buttons=(palm?[4,5]:[1,2,3]).map((i,j)=>`<button class="hand" data-do="hand:${i}" style="--hand:${['','#df442a','#2855b6','#128580','#d46b1d','#6242b4'][i]}">${palmArt(i)}<span><kbd>${j+1}</kbd>${hands[i]}</span></button>`).join('')
    }
  }else if(k==='action'){
    message=mine?'轮到你行动':'等待 '+who(frame.winner_id)+' 行动'
    if(mine&&!pending&&!m.delegated&&m.control!==3){
      buttons=btn('charge',thumb(m.hero,'聚气')+`<span>聚气</span><b>+${1+m.clone+m.charge_bonus} 气</b>`,'skillcard charge')
      buttons+=(frame.skills||[]).map((s,i)=>`<button class="skillcard ${s.issue?'locked':''}" data-do="skill:${i}" title="${esc(s.description)}">${thumb(s.owner||m.hero,s.name)}<span>${esc(catalog.labels[s.name]||s.name)}</span><b>${s.cost} 气</b></button>`).join('')
      hint='选择技能 · 长按查看详情'
    }
  }
  if(!m.alive)message='观战中'
  const mode=!m.alive?'应援':m.delegated?'取回操作':modes[m.control]
  $('#controls').innerHTML=`<div class="hud">${portraitFace(m)}<div><strong>${esc(m.label)}</strong><div class="health">${meter(m,game.heldHP?.get(m.id)??m.hp)}</div><b>ϟ ${m.energy} 气</b>${m.hero==='minato'?'<small> 苦无 '+Number(m.ftg_marks||0)+'</small>':''}${btn('controls',mode)}</div></div>
    <div class="fill"><div class="actions">${buttons}</div><div class="handhint">${hint}</div></div>`
  phase(message)
}
setInterval(()=>{
  const clock=$('#clock')
  if(!clock)return
  const left=Math.ceil((deadline-performance.now())/1000)
  if(left>0&&left<=3&&Number(clock.textContent)!==left&&!pending&&
    (aim||decision||reward||$('#controls .hand, #controls .charge')))sound('timer')
  clock.textContent=left>0?left:''
},150)
function submit(values,request=frame){
  if(pending||!request?.kind)return
  if(!send('input',{kind:request.kind,ticket:request.ticket,values}))return
  pending=true
  if(aim){aim=null;drawField()}
  closeDialog();controls()
}
function cast(index,target=-1){
  const s=frame.skills?.[index]
  if(!s||frame.kind!=='action'||pending)return
  if(s.issue){
    sound('reject')
    return dialog('inspect',s.name,`<p>${esc(s.description)}</p><b>${esc(s.issue)}</b>`)
  }
  if(s.targets.length&&target<0){
    sound('aim')
    aim=s;controls();drawField();return
  }
  if(s.confirm){
    sound(target>=0?'target':'aim')
    choice=[2,s.index,target,s.hp]
    dialog('confirm',s.name,`<p>${esc(s.description)}</p><b>${s.cost} 气${s.hp?' · 支付 '+s.hp+' 生命':''}${target>=0?'　→ '+esc(who(target)):''}</b>`,btn('confirm','确认释放','gold'))
  }else{sound('lock');submit([2,s.index,target,s.hp])}
}
function inspect(id,fromFlags=false){
  const p=player(id)
  if(!p)return
  if(aim&&!fromFlags){
    if(!aim.targets.includes(id)){sound('reject');return toast('请选择高亮目标')}
    return cast(aim.index,id)
  }
  const buffs=(game.buffs[id]||[]).map(b=>{
    const spent=b.id==='immortal_medal'?!p.immortal_medal:b.id==='niepan'?!p.niepan_active:false
    return `<p><b>${esc(b.name)}${spent?'（已消耗）':''}</b>　${esc(b.desc)}</p>`
  }).join('')
  dialog('inspect',p.name,`<p>${Number(p.hp)} / ${Number(p.max_hp)} 生命　${p.energy} 气</p>`+
    statusList(p,true).map(([icon,color,,title,note])=>`<div class="statusrow"><div class="flags">${sigil(icon,color,0,26)}</div><div><strong style="color:${color}">${esc(title)}</strong><div>${esc(note)}</div></div></div>`).join('')+
    (p.ftg_marks?`<p>飞雷神余量 ×${Number(p.ftg_marks)}</p>`:'')+buffs+
    (p.hero?`<div class="detail">${details(p.hero)}</div>`:''))
}


let options=[],picks=[]
function promptChoice(d){
  decision=d;pending=false
  const [a,b,c]=d.args
  let title, help='', list=[]
  const binary={
    bell:['招架','消耗钟发动招架'],glory:['宇智波的荣耀','夺取本回合行动权'],
    takeover:['别天神 · 夺舍','接管 '+who(a)],counter:['螺旋丸反击','消耗 2 气反击'],
    dodge:['幻影瞬身','消耗幻影闪避'],backtrack:['别天神','回溯到上一回合'],
    curtain:['夜之帷幕','开启夜幕']
  }
  if(binary[d.kind]){
    const [label,yes]=binary[d.kind]
    title=label
    if(d.kind==='curtain')help='开启后获得 1 气，本回合伤害归零，可发动梦之终结。'
    if(d.kind==='bell')help='首次受击减伤并反击，免疫同次攻击附带的控制。纯控制不触发招架。'
    if(d.kind==='glory')help='夺取本回合行动权，使原回合主本回合失去所有技能并受到 2 点伤害。发动不耗气，之后需重新累计聚气 4 点。'
    list=[[yes,[true]],[d.kind==='curtain'?'保持进攻':d.kind==='glory'?'保留荣耀':'放弃',[false]]]
  }else if(d.kind==='ftg'){
    title='飞雷神 · 拦截'
    help=(a+1)+' 号 '+esc(who(a))+' 向你发动攻击。'+(c?'可移除对方身上的飞雷神标记，免费闪避。':'')
    list=b.map(id=>['与 '+who(id)+' 换位',[1,id]])
    if(c)list.push(['闪避',[2,-1]])
    list.push(['跳过',[3,-1]])
  }else if(d.kind==='hiano'){
    title='日晕舞'
    list=['打满三段','第一段后衔接九十九','第二段后衔接九十九'].map((v,i)=>[v,[i]])
  }else if(d.kind==='hiroari'){
    if(picks.length===4)return submit(picks,d)
    title=`日影舞 · 第 ${picks.length+1} 段`
    list=a.map(id=>[who(id),[id]])
    list.push(['跳过本段',[-1]])
    if(picks.length)list.push(['撤回上一段',[]])
    if(picks.at(-1)>=0)list.push(['剩余段数攻击同一人',Array(4-picks.length).fill(picks.at(-1))])
  }else if(d.kind==='project'){
    title='投影技能'
    help='消耗 1 气复制一个主动技能。副本可跨回合保留，按原消耗使用一次。'
    list=d.options.map(([id,path,name])=>[who(id)+' · '+name,[id,path]])
    list.push(['跳过投影',[-1,'']])
  }else if(d.kind==='forge'){
    title='圣剑锻造 · '+who(c)
    help='为该角色选择免费施放的技能和目标。'
    list=d.options.map(([i,id,name])=>[name+(id===-1?' · 释放':' → '+who(id)),[i,id]])
  }else{
    title=d.kind==='dream'?'梦之终结 · 选择目标':'湖之加护 · 选择目标'
    list=a.map(id=>[who(id),[id]])
  }
  options=list.map(x=>x[1])
  phase(title)
  dialog('decision',title,(help?`<p>${help}</p>`:'')+list.map(([label],i)=>btn('decide:'+i,esc(label))).join(''),'',false,true)
}
function pickBuff(d){
  if(!game||d.floor!==game.floor||d.player_index!==game.seat)return
  reward=d
  game.choosingRewards=true
  phase('选择祝福')
  deadline=performance.now()+d.remaining*1000
  sound('reward')
  const choices=d.choices.map((b,i)=>btn('buff:'+i,`<i class="thumb" style="${crop(catalog.blessings[b.id])}"></i><b>${esc(b.name)}</b><small>${esc(b.desc)}</small>`,'reward')).join('')
  dialog('reward',`第 ${d.floor} 层通过 · 选择祝福`,`<div class="flex">${choices}</div>`,'',true,true)
}
function conclude(d,tower=false){
  const rec=d.match_record, winner=d.winner_id, team=tower?(d.victory?1:2):rec?.winning_team_id
  if(!rec?.stopped_early&&game?.strikes&&globalThis.Court3D?.enabled){
    for(const hit of [...game.strikes.values()].sort((a,b)=>b.at-a.at)){
      const caster=player(hit.source),victim=player(hit.target)
      if(!hit.out||hit.round!==frame.round||!caster?.alive||!victim||victim.alive||caster.team&&caster.team===victim.team)continue
      if(hit.source!==winner&&(!team||team!==caster.team))continue
      const name=who(hit.source)+'   /   '+(catalog.labels?.[hit.name]||hit.name||'普攻')
      if(globalThis.Court3D.finish(hit,name,()=>results(d,tower))){
        game.ending=true
        deadline=0;pending=true
        closeDialog();cancelConnection()
        delete sessionStorage.ajokeResume
        return
      }
    }
  }
  results(d,tower)
}
function results(d,tower=false){
  delete sessionStorage.ajokeResume
  if(tower)finishCheckpoint(d)
  const rec=d.match_record
  const list=Object.values(tower?d.stats:rec.player_stats)
  const m=player(game.seat)
  const won=tower?d.victory:d.winner_id===game.seat||(rec.winning_team_id && rec.winning_team_id===m?.team)
  const title=tower?(won?'尖塔通关':'挑战结束'):(won?'对战胜利':'对战结束')
  const stats=list.map(s=>`<div class="endstat"><strong>${esc(s.player_name || s.char_name)}</strong><span>${s.win_count}</span><span>${Number(s.total_damage_dealt??s.damage_dealt)}</span><span>${Number(s.total_damage_taken??s.damage_taken)}</span><span>${Number(s.total_healing??s.healing)}</span></div>`).join('')
  const text=tower?`第 ${d.floor} 层`:`${rec.total_rounds} 回合　·　${rec.tiebreak_count} 次加赛　·　${rec.winning_team_id?'队 '+rec.winning_team_id:esc(who(d.winner_id))} 胜出`
  sound(won?'victory':'defeat')
  line(m?.hero,won?'win':'lose',true)
  track(tower?'spire':'crossing')
  view('result',`<header>${back}<h1>${title}</h1>${btn('logs','战报')}</header>
    ${d.save_error?'<div class="notice">'+esc(d.save_error)+'</div>':''}
    <div class="panel fill scroll"><h2>${text}</h2><hr><div class="endstat"><b>角色</b><b>胜场</b><b>伤害</b><b>承伤</b><b>治疗</b></div>${stats}</div>
    <div class="flex">${btn('home','返回主菜单','fill')}${btn('again',game.code?'返回联机大厅':'再来一局','gold fill')}</div>`,tower?'tower':'')
  cancelConnection()
}
function receive([type,d]){
  switch(type){
    case 'room':{
      if(!room){selected=null;sound('lock')}
      room=d;swap=null
      selected=room.slots.find(s=>s.peer_id===room.me)?.character||null
      picker('room')
      break
    }
    case 'chat':
      if(d.name!==pref.nick)sound('target')
      chat.push(d.name+'　'+d.text);updateChat();if(modal!=='chat')toast(chat.at(-1));break
    case 'start':enterBattle(d);break
    case 'superseded':goHome();toast('这次挑战已在其他页面打开');break
    case 'resume_failed':
      if(d.retryable||d.message==='座位仍在连接中，请稍后重试。'){lost();break}
      goHome();dialog('expired','无法恢复对局',esc(d.message));break
    case 'error':
      sound('reject')
      if(room||game)toast(d.message)
      else{cancelConnection();closeDialog();toast(d.message)}
      break
    case '10':case '13':
      clearTimeout(reconnectTimer)
      updateFrame(d);break
    case '11':reveal(d,false);break
    case '17':reveal(d,true);break
    case '12':effect(d);break
    case '14':
      if(d.ticket!=null && d.ticket!==frame.ticket)break
      if(!frame.decided?.includes(d.player_id)){
        (frame.decided??=[]).push(d.player_id)
        const status=$('#p'+d.player_id+' .intent')
        if(status)status.textContent='已选'
        if(d.player_id===game?.seat && !game.choosingRewards)controls()
      }
      break
    case '15':
      deadline=performance.now()+d.remaining*1000
      if(!sameDecision(d)){picks=[];promptChoice(d)}
      break
    case '16':{
      const p=player(d.pid)
      if(p){
        p.control=d.mode;p.delegated=d.delegated
        if(p.id===game.seat){
          if(modal==='controls')closeDialog()
          if(!modal&&!game.choosingRewards)controls()
        }
      }
      break
    }
    case '21':case '22':log(who(d.player_id)+(type==='21'?' 已断线，AI 接管':' 已重新连接'));break
    case '41':toast(who(d.sender_id)+' · '+d.message);break
    case '40':conclude(d);break
    case '62':case '67':
      reward=null
      game.choosingRewards=!!d.choosing_rewards
      deadline=0
      game.floor=d.floor;game.buffs=d.buffs_per_player;game.initial=0;game.heldHP=null;game.strikes=null
      log(`第 ${d.floor} 层　${d.enemy_name}`)
      game.saveError=d.save_error
      if(type==='62'){closeDialog();toast(game.saveError||'第 '+d.floor+' 层 · '+d.enemy_name)}
      break
    case '63':pickBuff(d);break
    case '64':
      if(d.player_index===game.seat){
        reward=null;deadline=0
        if(modal==='reward')closeDialog()
        phase('等待队友选择祝福')
      }
      log(who(d.player_index)+' 获得 '+d.buff.name);break
    case '65':conclude(d,true);break
    case '66':
      track('spire')
      game.choosingRewards=true
      deadline=0
      phase('通过第 '+d.floor+' 层');break
  }
}
function send(op,body={}){
  if(ws?.readyState!==WebSocket.OPEN){toast('连接已断开');return false}
  ws.send(JSON.stringify({...body,op}))
  return true
}
function cancelConnection(){
  clearTimeout(reconnectTimer)
  if(ws){ws.onclose=ws.onmessage=ws.onopen=null;ws.close();ws=null}
  room=null
}
async function connect(op,params){
  cancelConnection()
  chat=[]
  const nick=$('#nick')?.value.trim()||pref.nick
  pref.nick=nick;persist()
  dialog('connect','正在连接',`<p>正在进入${labels[params.mode]||'房间'}…</p>`,btn('abort','取消'),false,true)
  const url=location.hostname==='127.0.0.1'||location.hostname==='localhost'?'ws://127.0.0.1:17779':`wss://${location.host}/a-joke/play`
  const socket=new WebSocket(url)
  ws=socket
  try{await loadHeroes()}catch{
    cancelConnection();closeDialog();toast('加载失败，请重试');return
  }
  if(ws!==socket)return
  const begin=()=>send(op,{nick,...params})
  socket.onmessage=event=>{if(ws===socket)receive(JSON.parse(event.data))}
  socket.onclose=()=>{
    if(ws!==socket)return
    clearTimeout(reconnectTimer)
    if(sessionStorage.ajokeResume && page==='battle' && op!=='resume'){
      reconnectTimer=setTimeout(()=>connect('resume',JSON.parse(sessionStorage.ajokeResume)),900)
      toast('正在重连…')
    }else lost()
  }
  reconnectTimer=setTimeout(()=>{if(modal==='connect'||(op==='resume'&&!game?.players.length))lost()},9000)
  if(socket.readyState===WebSocket.OPEN)begin()
  else if(socket.readyState===WebSocket.CONNECTING)socket.onopen=begin
  else lost()
}
function lost(){
  sound('reject')
  cancelConnection()
  dialog('connect','连接已断开','<p>请检查网络。进行中的联机对局可以尝试重连。</p>',btn('home','返回主菜单')+(sessionStorage.ajokeResume?btn('resume','重新连接','gold'):''),false,true)
}
function goHome(){
  stopVoice()
  cancelConnection()
  delete sessionStorage.ajokeResume
  game=null; selected=null;allies=[];grade='';showArt=demo=false
  view('home','')
  track('crossing')
}
function solo(resume=false){
  const tower=page==='tower'
  prepareBoard(tower,tower?[selected,...allies]:[selected,...Array(count)])
  connect('solo',{mode:tower?'tower':'classic', id:selected,allies,count,demo,save:localStorage.towerKey||'',resume,ai_difficulty:aiDifficulty()})
}


function command(action){
  const [op,key]=action.split(':')
  const i=Number(key)
  switch(op){
    case 'home':return goHome()
    case 'back':
      if(page==='room'){cancelConnection();grade='';return online()}
      return goHome()
    case 'again':
      if(game?.code){goHome();return online()}
      {const type=game.mode;game=null;track(type==='tower'?'spire':'crossing');return picker(type)}
    case 'close':
      if(modal==='confirm')choice=null
      closeDialog();break
    case 'abort':cancelConnection();closeDialog();break
    case 'fullscreen':
      if(document.fullscreenElement)document.exitFullscreen()
      else document.documentElement.requestFullscreen?.().catch(()=>toast('浏览器不支持全屏'))
      break
    case 'settings':settings();break
    case 'menu':{
      const stage=globalThis.Court3D
      dialog('menu','对战菜单',`<p>${game.code?'离开后本局将交由 AI 接管。':game.save?esc(game.saveError||'离开后可以从当前层入口继续。'):'离开后本局进度将丢失。'}计时不会暂停。</p><div class="buttons">${btn('stage',stage?.available?'3D 战场 · '+(stage.enabled?'开':'关'):'静态战场','',!stage?.available)}${btn('view','视角 V','',!stage?.enabled)}${game.mode==='tower'?'':btn('time','天色 T','',!stage?.enabled)}</div>`,btn('settings','设置')+btn('home','退出对战')+btn('close','继续','gold'))
      break
    }
    case 'stage':globalThis.Court3D?.toggle();closeDialog();break
    case 'time':globalThis.Court3D?.time();closeDialog();break
    case 'view':globalThis.Court3D?.camera();closeDialog();break
    case 'speed':
      pref.speed=pref.speed===1?1.5:pref.speed===1.5?2:1
      $('[data-do=speed]').textContent=pref.speed+'×'
      persist();break
    case 'online':online();break
    case 'classic':case 'tower':
      selected=op==='tower'?'naruto':null
      count=3;allies=[];grade='';showArt=demo=false
      track(op==='tower'?'spire':'crossing')
      return picker(op)
    case 'less':case 'more':
      count=Math.min(page==='online'?8:7,Math.max(page==='online'?2:1,count+(op==='less'?-1:1)))
      if(page==='online')$('#count').textContent=count
      else picker(page)
      break
    case 'grade':grade=key;picker(page);$('.cards').scrollTop=0;break
    case 'demo':demo=!demo;grade='';selected=null;picker(page);break
    case 'profile':showArt=!showArt;picker(page);break
    case 'pick':
      sound('select')
      line(key,'intro',true)
      selected=key;showArt=false
      if(page==='room')send('select',{id:key})
      else if(page==='tower')allies=allies.filter(v=>v!==key)
      picker(page);break
    case 'addAlly':dialog('allies','选择 AI 队友',`<div class="grid" style="grid-template-columns:repeat(3,1fr)">${roster.filter(id=>id!==selected&&!allies.includes(id)).map(id=>btn('friend:'+id,esc(hero(id).short))).join('')}</div>`,'',true);break
    case 'friend':allies.push(key);picker(page);break
    case 'ally':if(i>0)allies.splice(i-1,1);picker(page);break
    case 'play':
      if(page==='tower'&&localStorage.towerKey)dialog('reset','开始新挑战','<p>已有的尖塔进度会被新队伍覆盖。</p>',btn('restart','开始新挑战','gold'))
      else solo()
      break
    case 'restart':solo();break
    case 'continue':solo(true);break
    case 'create':grade='';showArt=demo=false;connect('create',{mode:key,count:key==='tower'?3:key==='2v2'?4:count,limits,ai_difficulty:aiDifficulty()});break
    case 'join':{
      const code=$('#code').value.trim().toUpperCase()
      if(!/^[A-Z0-9]{6}$/.test(code))return toast('请输入完整的六位房间码')
      grade='';showArt=demo=false;connect('join',{code});break
    }
    case 'resume':connect('resume',JSON.parse(sessionStorage.ajokeResume));break
    case 'copy':
      navigator.clipboard?.writeText(room.room_code).then(()=>toast('房间码已复制')).catch(()=>toast(room.room_code));break
    case 'chat':showChat();break
    case 'send':{
      const text=$('#text').value.trim()
      if(text){send('chat',{text});chat.push('我　'+text);updateChat();$('#text').value=''}
      break
    }
    case 'limits':showLimits();break
    case 'saveLimits':
      for(const el of document.querySelectorAll('[data-limit]'))limits[el.dataset.limit]=Math.max(3,Math.min(120,Math.floor(el.valueAsNumber||3)))
      send('limits',{limits});closeDialog();break
    case 'add':case 'ready':case 'start':send(op);break
    case 'seat':
      if(swap!=null){if(swap!==i)send('swap',{a:swap,b:i});swap=null;picker('room')}
      else if(room.slots[i].is_ai)dialog('bot','AI 座位',`<p>${esc(room.slots[i].player_name)}</p>`,btn('remove:'+i,'移除')+btn('swap:'+i,'换位','gold'))
      else{swap=i;picker('room');toast('点击另一个座位换位')}
      break
    case 'remove':send('remove',{index:i});closeDialog();break
    case 'swap':swap=i;closeDialog();picker('room');break
    case 'logs':showLogs();break
    case 'controls':{
      const m=player(game.seat)
      if(!m.alive)return dialog('controls','观战应援',['漂亮的反击！','加油！','好险！','精彩！'].map(s=>btn('cheer:'+s,s)).join(''))
      if(m.delegated)return send('control',{mode:0})
      dialog('controls','操作方式',modes.slice(0,game.code&&game.mode!=='tower'?2:4).map((name,j)=>btn('mode:'+j,name,m.control===j?'gold':'')).join('')+'<p>自动出拳保留你的行动选择。半自动会代为聚气，遇到关键决策时交还操作。</p>');break
    }
    case 'cheer':send('cheer',{text:key});closeDialog();break
    case 'mode':send('control',{mode:i});closeDialog();break
    case 'hand':sound('gesture');submit([i>=4?i===4:i]);break
    case 'unit':inspect(i);break
    case 'skill':cast(i);break
    case 'charge':sound('lock');submit([1,-1,-1,0]);break
    case 'confirm':if(choice){sound('lock');submit(choice)}break
    case 'cancel':sound('ui_back');aim=null;drawField();controls();break
    case 'decide':
      if(decision.kind==='hiroari'){
        if(options[i].length)picks.push(...options[i])
        else picks.pop()
        promptChoice(decision)
      }else submit(options[i],decision)
      break
    case 'buff':
      if(!reward||reward.floor!==game.floor||!reward.choices[i])break
      if(!send('reward',{id:reward.choices[i].id,floor:reward.floor}))break
      reward=null;deadline=0
      closeDialog();phase('等待队友选择祝福');break
  }
}
root.addEventListener('pointerdown',event=>{
  cancelHold()
  const button=event.target.closest('[data-do^="skill:"]')
  if(!button||modal||page!=='battle')return
  const s=frame.skills?.[button.dataset.do.split(':')[1]]
  if(!s)return
  const current=frame
  const timer=hold=setTimeout(()=>{
    if(hold!==timer||frame!==current||modal||page!=='battle')return
    dialog('inspect',s.name,`<p>${esc(s.description)}</p><b>${esc(s.issue)}</b>`)
  },480)
})
root.addEventListener('pointerover',event=>{
  if(event.pointerType!=='mouse')return
  const button=event.target.closest('button[data-do]')
  if(button&&!button.disabled&&!button.contains(event.relatedTarget))sound('ui_tick')
})
for(const key of ['pointerup','pointercancel','pointermove'])root.addEventListener(key,cancelHold)
addEventListener('blur',cancelHold)
root.addEventListener('click',event=>{
  const button=event.target.closest('button[data-do]')
  if(!button||button.disabled||(modal&&!overlay.contains(button)))return
  if(!theme||[...loops.values()].some(a=>a.paused))track(theme||'crossing',pressure)
  const op=button.dataset.do.split(':')[0]
  if(!['hand','pick','skill','charge','confirm','cancel'].includes(op)&&!(op==='unit'&&aim))
    sound(['back','home','abort','close'].includes(op)?'ui_back':'ui_click')
  if(button.classList.contains('unit')&&event.target.closest('.flags'))return inspect(Number(button.dataset.id),true)
  Promise.resolve(command(button.dataset.do)).catch(e=>{console.error(e);toast('暂时无法加载，请重试')})
})
root.addEventListener('input',event=>{
  const el=event.target
  if(el.dataset.pref){
    pref[el.dataset.pref]=Number(el.value)
    persist()
    if(['music','ambience'].includes(el.dataset.pref))track(theme||'crossing',pressure)
    if(el.dataset.pref==='voice'){
      if(!pref.voice)stopVoice()
      else if(speech)speech.volume=pref.voice/100
    }
  }
})
addEventListener('keydown',event=>{
  if(event.repeat)return
  if(event.key==='Escape'){
    if(modal){if(!['connect','decision','reward'].includes(modal))command('close')}
    else if(aim)command('cancel')
    else if(page==='battle')command('menu')
    else if(page!=='home')command('back')
    return
  }
  if(event.target.matches('input,select')){
    if(event.key==='Enter'&&event.target.id==='code')command('join')
    if(event.key==='Enter'&&event.target.id==='text')command('send')
    return
  }
  if(page!=='battle'||modal)return
  if(event.code==='KeyV')globalThis.Court3D?.camera()
  if(event.code==='KeyT')globalThis.Court3D?.time()
  if(['1','2','3'].includes(event.key))document.querySelectorAll('.hand')[Number(event.key)-1]?.click()
  else if(event.code==='Space'){event.preventDefault();$('.charge')?.click()}
})
if(sessionStorage.ajokeResume){
  dialog('resume','继续对战','<p>有一场尚未结束的联机对战。</p>',btn('home','返回主菜单')+btn('resume','重新连接','gold'))
}
