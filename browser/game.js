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
pref.speed ||= 1
const persist = () => localStorage.setItem('ajoke.settings', JSON.stringify(pref))
const esc = t => String(t ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
const btn = (op,text,cls='',disabled=false) => `<button data-do="${esc(op)}" class="${cls}" ${disabled?'disabled':''}>${text}</button>`
const back = btn('back','← 返回','ghost')
let page = 'home', catalog, roster, selected, grade = '', showArt = false, demo = false, count = 4
let room, swap, allies = [], chat = [], limits = {}, game, ws, reconnectTimer, modal = '', timer
const music = new Audio()
music.loop = true
let musicTimer
function track(key) {
  clearTimeout(musicTimer)
  music.volume = pref.music/100
  if (!pref.music) return music.pause()
  if (music.dataset.track!==key) {
    music.pause()
    music.dataset.track=key
  }
  musicTimer=setTimeout(()=>{
    if (!music.src.endsWith('/'+key+'.mp3')) music.src=key+'.mp3'
    music.play().catch(()=>{})
  },1200)
}
function sound(key) {
  if (!pref.sound) return
  const a=new Audio(key+'.mp3')
  a.volume=pref.sound/120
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
    ['music','背景音乐'],['sound','音效']
  ].map(([k,label])=>`<label class="row">${label}<input data-pref="${k}" value="${pref[k]}" type="range" min="0" max="100"></label>`).join('')+
    `<label class="row">演出速度<select data-pref="speed">${[1,1.5,2].map(v=>`<option ${v===pref.speed?'selected':''} value="${v}">${v} ×</option>`).join('')}</select></label>
    <p>键盘 1、2 选择手心或手背，1、2、3 选石头、剪刀或布，空格聚气。点击角色可查看技能与状态。</p>`,btn('fullscreen','切换全屏')+btn('close','完成','gold'))
}
function view(next,content,cls=''){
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
function actor(id,enemy,flip=false,gate=false){
  const name=gate?'mightgai_gate':enemy?enemy.sprite:hero(id)?.sprite && id
  return `<i class="sprite ${name?'':'round'}" style="--flip:${flip?-1:1};background-image:url(${name || 'face-'+(enemy?.id||id)}.webp)"></i>`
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
  for(const id of players)if(hero(id)?.sprite)prepareArt(id)
}
function details(id,profile=false){
  const h=hero(id)
  if(!h) return '<h2>请选择角色</h2><p class="muted">点击左侧角色加入队伍</p>'
  const top=`<div class="flex top"><div class="face">${actor(id)}</div><div class="fill"><h2>${esc(h.name)}</h2><p class="desc"><b>${h.grade} 级</b>　·　${esc(h.role)}</p><p class="desc">生命 ${h.hp}　/　普攻 ${h.skills[0].cost} 气</p></div>
   ${profile&&h.profile>=0?btn('profile',showArt?'技能':'立绘'):''}</div>`
  if(profile && showArt && h.profile>=0) return top+`<div class="profile"><i style="background-image:url(stand_0${1+Math.floor(h.profile/2)}.webp);background-position:${h.profile%2*100}% 0"></i></div>`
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
const lanes=[[],[[50,50]],[[26,70],[74,27]],[[40,72],[19,27],[78,27]],[[33,72],[18,26],[78,24],[82,72]],[[50,73],[17,65],[30,23],[69,23],[84,65]],[[32,75],[12,50],[32,21],[68,21],[88,50],[68,75]],[[37,76],[11,58],[24,21],[49,21],[74,21],[90,58],[63,76]],[[38,76],[14,70],[14,22],[38,22],[62,22],[86,22],[86,70],[62,76]]]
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
  view('battle',`<header><div class="badge" id="round">R1</div><div id="location" class="tag"></div><div class="turn"><strong id="phase">对战准备中</strong><span id="clock"></span></div>
    <div class="fill"></div>${btn('speed',pref.speed+'×','circle')}${btn('logs','☷','circle')}${btn('menu','☰','circle')}</header>
    <div id="field"></div><div id="controls"></div>`,'arena')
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
    game.order=d.seats??d.players.filter(p=>p.alive).map(p=>p.id)
    if(!game.initial)game.initial=d.players.length
    drawField()
  }
  $('#round').textContent='R'+d.round
  $('#location').textContent=game.mode==='tower'?'尖塔 · 第 '+game.floor+' 层':labels[game.mode]
  if(game.choosingRewards)phase(reward?'选择祝福':'等待队友选择祝福')
  else if(!keep)controls()
}
function flags(p,detailed=false){
  const marks=[]
  for(const [name,ids] of [['飞雷神',p.ftg_marked_by],['解',p.jiedu_by]]){
    if(!ids?.length)continue
    if(detailed){
      const sources=ids.map(id=>(id+1)+' 号 '+(id===game.seat?'我':player(id)?.name||'')).join('、')
      marks.push((name==='解'?'【解】':'飞雷神标记')+'　来自 '+sources)
    }else marks.push(name+(ids.length>1?'×'+ids.length:''))
  }
  const effects=[p.shield===-1?['圣盾',true]:['盾',p.shield],['麻痹',p.paralyze],['击飞',p.knockdown],['分身',p.clone],['门',p.gate_count],['钟',p.bell_count],['飞雷神余量',p.ftg_marks],['幻影',p.phantom_count],['无敌',p.invincible_turns],['怒',p.fury_marks],['封印',p.skill_disabled],['九尾',p.nine_tails_stage],['灼烧',p.burning],['夜幕',p.night],['双倍',p.double],['招架',p.counter_stance],['延迟伤害',p.delayed_dmg?.length]].filter(x=>x[1]>0).map(([k,v])=>k+(v===true?'':'×'+v)).join(' ')
  return [...marks,effects].filter(Boolean).join(detailed?'\n':' ')
}
function drawField(){
  const live=game.players.filter(p=>p.alive)
  const tower=game.mode==='tower'
  const court=tower?(game.floor%4===0?'spire_eclipse':'spire_nave'):live.length>=game.initial?'sun_court':live.length<=2?'stellar_court':'dusk_court'
  screenEl.style.setProperty('--court',`url(${court}.webp)`)
  const order=game.order.filter(id=>player(id)?.alive)
  for(const p of live)if(!order.includes(p.id))order.push(p.id)
  const start=order.indexOf(game.seat)
  if(start>0)order.push(...order.splice(0,start))
  const n=order.length
  const layout=lanes[n] || order.map((_,i)=>[8+84*(i%5)/4,i<5?24:73])
  const height=[0,153,168,151,147,137,127,124,120][n]||112
  const field=$('#field')
  for(const el of [...field.children])if(!order.includes(+el.dataset.id))el.remove()
  order.forEach((id,i)=>{
    const p=player(id),[x,y]=layout[i],mine=id===game.seat
    let node=$('#p'+id)
    if(!node){
      node=document.createElement('button')
      node.id='p'+id;node.dataset.id=id;node.dataset.do='unit:'+id
      node.innerHTML='<div class="state"></div><div class="flags"></div>'
      field.append(node)
    }
    node.className='unit'+(mine?' mine':'')+(aim?(aim.targets.includes(id)?' target':' dim'):'')+(frame.kind==='action'&&frame.winner_id===id?' active':'')
    node.style.cssText=`left:${x}%;top:${y}%;--h:${height}px;--w:${height+6}px`
    const identity=p.hero+p.char_id+(p.gate_count>=8)+(x>50)
    if(node.dataset.identity!==identity){
      node.querySelector('.sprite')?.remove()
      node.dataset.identity=identity
      const enemy=catalog.enemies[p.char_id]
      const gate=p.hero==='mightgai'&&p.gate_count>=8
      const art=actor(p.hero,enemy,x>50,gate)
      if(hero(p.hero)?.sprite){
        node.insertAdjacentHTML('afterbegin',actor('',{id:p.hero},false))
        prepareArt(gate?'mightgai_gate':p.hero).then(image=>{
          if(image&&node.dataset.identity===identity)node.querySelector('.sprite').outerHTML=art
        })
      }else node.insertAdjacentHTML('afterbegin',art)
    }
    const name=(mine?'我 · ':p.team?'队'+p.team+' · ':'')+p.label
    node.title=p.name+' · '+p.label+' '+flags(p,true)
    node.querySelector('.state').innerHTML=`<strong>${esc(name)}</strong><div class="hp" style="--hp:${Math.max(0,Math.min(100,100*p.hp/p.max_hp))}%">HP ${Number(p.hp)}/${Number(p.max_hp)}</div><b>${p.energy}</b>`
    node.querySelector('.flags').textContent=flags(p)
  })
}
function animate(id,key){
  const sprite=$('#p'+id+' .sprite:not(.round)')
  if(!sprite)return
  const move=catalog.moves[key]||[0]
  clearTimeout(sprite.step)
  let at=0
  function next(){
    const n=move[at++]||0
    sprite.style.backgroundPosition=(n%4)*100/3+'% '+(n<4?0:100)+'%'
    if(at<move.length)sprite.step=setTimeout(next,85/pref.speed)
  }
  next()
}
function float(id,content){
  const el=$('#p'+id)
  if(!el)return
  el.querySelector('.reveal')?.remove()
  const item=document.createElement('div')
  item.className='reveal'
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
    float(id,palmArt(palm?(g?4:5):g)+(ids.includes(+id)?'<label>'+(palm?'晋级':'胜出')+'</label>':''))
  }
  sound('reveal')
  log(palm?(d.draw?'黑白配平局，重新选择':names+(ids.length===1?' 单独晋级，无需出拳':' 晋级猜拳')):result.is_draw?'平局，重新出拳':names+(ids.length>1?' 进入加赛':' 获得行动权'))
}
function effect(d){
  const p=player(d.player_id)
  if(d.type==='skill'){
    for(const e of d.logs){
      const dmg=e.result?.damage_dealt||0
      const target=player(e.target_id)
      if(target && e.result){
        target.hp=e.result.remaining_hp??target.hp
        if(e.result.ftg_removed)target.ftg_marked_by=[]
        const shield=e.result.remaining_shield??e.result.total_shield??(e.effect_type===1?e.result.shield_value:null)
        if(shield!=null)target.shield=shield
        else if(e.result.shield_gained)target.shield+=e.result.shield_gained
      }
      log(`${who(e.attacker_id)} 使用 ${e.skill_name||'技能'} → ${e.result?.summon_name||who(e.target_id)}${e.result?.counter_immune?'　免疫控制':dmg?'　−'+Number(dmg):''}`)
      animate(e.attacker_id,'attack')
      if(dmg){
        animate(e.target_id,'hit')
        float(e.target_id,`<label>−${Number(dmg)}</label>`)
      }
    }
    drawField()
    const first=d.logs[0]
    if(first)sound(first.effect_type===4?'heal':!first.skill_name||first.skill_name==='普攻'?'attack':'skill')
  }else if((d.type==='charge'||d.type==='hp_payment') && p){
    p.energy=d.energy
    if(d.type==='hp_payment')p.hp=d.hp
    drawField()
    if(p.id===game.seat)controls()
  }else if(d.type==='gather' && p){
    log(p.label+' 聚气');animate(p.id,'charge');sound('charge')
    float(p.id,'<label>聚气</label>')
  }else if(d.type==='eliminated' && p){
    p.alive=false
    log(p.label+' 离场');sound('eliminate');drawField()
  }else if(d.type==='ftg_mark_applied'||d.type==='jiedu_applied'){
    const target=player(d.target_id)
    if(!target)return
    const ids=target[d.type==='jiedu_applied'?'jiedu_by':'ftg_marked_by']??=[]
    if(!ids.includes(d.attacker_id))ids.push(d.attacker_id)
    drawField()
  }else if(d.type==='ftg_swap'||d.type==='ftg_dodge'){
    const swap=d.type==='ftg_swap'
    const target=player(swap?d.swapped_id:d.attacker_id)
    if(target?.ftg_marked_by)target.ftg_marked_by=target.ftg_marked_by.filter(id=>id!==(swap?d.swapper_id:d.player_id))
    if(swap)game.order=game.order.map(id=>id===d.swapper_id?d.swapped_id:id===d.swapped_id?d.swapper_id:id)
    drawField();sound(swap?'teleport':'dodge')
  }else if(d.type==='counter_triggered'){
    const attacker=player(d.attacker_id)
    if(attacker && d.attacker_hp!=null)attacker.hp=d.attacker_hp
    sound('shield')
  }else if((d.type==='burn_damage'||d.type==='delayed_damage') && p){
    p.hp=d.hp
    drawField()
  }else if(d.type==='tiebreak_winner'){
    log(who(d.player_id)+' 加赛胜出')
  }else if(d.type==='tower_blessing_triggered'){
    if(p && d.blessing_name==='免死金牌')p.immortal_medal=false
    if(p && d.blessing_name==='涅槃')p.niepan_active=false
    log(who(d.player_id)+' 发动 '+d.blessing_name)
  }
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
      message=palm?'手心手背 · 请选择':k==='tiebreak'?'加赛 · 请出拳':'选择你的手势'
      hint=palm?'人数少的一方晋级，平分或全同则重选':'石头胜剪刀　·　剪刀胜布　·　布胜石头'
      buttons=(palm?[4,5]:[1,2,3]).map(i=>`<button class="hand" data-do="hand:${i}" style="--hand:${['','#e76749','#4380d9','#1fab91','#f59739','#7655d1'][i]}">${palmArt(i)}<span>${hands[i]}</span></button>`).join('')
    }
  }else if(k==='action'){
    message=mine?'轮到你行动':'等待 '+who(frame.winner_id)+' 行动'
    if(mine&&!pending&&!m.delegated&&m.control!==3){
      buttons=(frame.skills||[]).map((s,i)=>`<button class="skillcard ${s.issue?'locked':''}" data-do="skill:${i}" title="${esc(s.description)}">${thumb(s.owner||m.hero,s.name)}<b>${s.cost} 气</b><span>${esc(catalog.labels[s.name]||s.name)}</span></button>`).join('')+btn('charge',thumb(m.hero,'聚气')+`<span>聚气 +${1+m.clone+m.charge_bonus}</span>`,'skillcard charge')
    }
  }
  if(!m.alive)message='观战中'
  const mode=!m.alive?'应援':m.delegated?'取回操作':modes[m.control]
  $('#controls').innerHTML=`<div class="hud"><img src="face-${m.hero}.webp" alt=""><div><strong>${esc(m.label)}　<b>${m.energy} 气</b></strong><br>${btn('controls',mode)}</div></div>
    <div class="fill"><div class="actions">${buttons}</div><div class="handhint">${hint}</div></div>`
  if(hint) $('.actions').scrollLeft=$('.actions').scrollWidth
  phase(message)
}
setInterval(()=>{
  if($('#clock')) $('#clock').textContent=deadline>performance.now()?Math.ceil((deadline-performance.now())/1000)+' s':''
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
  if(s.issue)return dialog('inspect',s.name,`<p>${esc(s.description)}</p><b>${esc(s.issue)}</b>`)
  if(s.targets.length&&target<0){
    aim=s;controls();drawField();return
  }
  if(s.confirm){
    choice=[2,s.index,target,s.hp]
    dialog('confirm',s.name,`<p>${esc(s.description)}</p><b>${s.cost} 气${s.hp?' · 支付 '+s.hp+' 生命':''}${target>=0?'　→ '+esc(who(target)):''}</b>`,btn('confirm','确认释放','gold'))
  }else submit([2,s.index,target,s.hp])
}
function inspect(id,fromFlags=false){
  const p=player(id)
  if(!p)return
  if(aim&&!fromFlags){
    if(!aim.targets.includes(id))return toast('请选择高亮目标')
    return cast(aim.index,id)
  }
  const buffs=(game.buffs[id]||[]).map(b=>{
    const spent=b.id==='immortal_medal'?!p.immortal_medal:b.id==='niepan'?!p.niepan_active:false
    return `<p><b>${esc(b.name)}${spent?'（已消耗）':''}</b>　${esc(b.desc)}</p>`
  }).join('')
  dialog('inspect',p.name,`<p>${Number(p.hp)} / ${Number(p.max_hp)} 生命　${p.energy} 气</p>`+
    flags(p,true).split('\n').filter(Boolean).map(line=>`<p>${esc(line)}</p>`).join('')+buffs+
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
    if(d.kind==='glory')help='消耗 4 气，夺取本回合行动权并对原回合主造成 2 点伤害。'
    list=[[yes,[true]],[d.kind==='curtain'?'保持进攻':'放弃',[false]]]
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
  view('result',`<header>${back}<h1>${title}</h1>${btn('logs','战报')}</header>
    ${d.save_error?'<div class="notice">'+esc(d.save_error)+'</div>':''}
    <div class="panel fill scroll"><h2>${text}</h2><hr><div class="endstat"><b>角色</b><b>胜场</b><b>伤害</b><b>承伤</b><b>治疗</b></div>${stats}</div>
    <div class="flex">${btn('home','返回主菜单','fill')}${btn('again',game.code?'返回联机大厅':'再来一局','gold fill')}</div>`,tower?'tower':'')
  cancelConnection()
}
function receive([type,d]){
  switch(type){
    case 'room':{
      if(!room) selected=null
      room=d;swap=null
      selected=room.slots.find(s=>s.peer_id===room.me)?.character||null
      picker('room')
      break
    }
    case 'chat':chat.push(d.name+'　'+d.text);updateChat();if(modal!=='chat')toast(chat.at(-1));break
    case 'start':enterBattle(d);break
    case 'superseded':goHome();toast('这次挑战已在其他页面打开');break
    case 'resume_failed':
      if(d.retryable||d.message==='座位仍在连接中，请稍后重试。'){lost();break}
      goHome();dialog('expired','无法恢复对局',esc(d.message));break
    case 'error':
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
    case '40':results(d);break
    case '62':case '67':
      reward=null
      game.choosingRewards=!!d.choosing_rewards
      deadline=0
      game.floor=d.floor;game.buffs=d.buffs_per_player;game.initial=0
      log(`第 ${d.floor} 层　${d.enemy_name}`)
      game.saveError=d.save_error
      if(type==='62'){closeDialog();toast(game.saveError||'第 '+d.floor+' 层 · '+d.enemy_name)}
      if(d.floor===16)track('zeus')
      break
    case '63':pickBuff(d);break
    case '64':
      if(d.player_index===game.seat){
        reward=null;deadline=0
        if(modal==='reward')closeDialog()
        phase('等待队友选择祝福')
      }
      log(who(d.player_index)+' 获得 '+d.buff.name);break
    case '65':results(d,true);break
    case '66':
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
  cancelConnection()
  dialog('connect','连接已断开','<p>请检查网络。进行中的联机对局可以尝试重连。</p>',btn('home','返回主菜单')+(sessionStorage.ajokeResume?btn('resume','重新连接','gold'):''),false,true)
}
function goHome(){
  cancelConnection()
  delete sessionStorage.ajokeResume
  game=null; selected=null;allies=[];grade='';showArt=demo=false
  view('home','')
  track('crossing')
}
function solo(resume=false){
  const tower=page==='tower'
  prepareBoard(tower,tower?[selected,...allies]:[selected,...Array(count)])
  connect('solo',{mode:tower?'tower':'classic', id:selected,allies,count,demo,save:localStorage.towerKey||'',resume})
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
      {const type=game.mode;game=null;return picker(type)}
    case 'close':
      if(modal==='confirm')choice=null
      closeDialog();break
    case 'abort':cancelConnection();closeDialog();break
    case 'fullscreen':
      if(document.fullscreenElement)document.exitFullscreen()
      else document.documentElement.requestFullscreen?.().catch(()=>toast('浏览器不支持全屏'))
      break
    case 'settings':settings();break
    case 'menu':
      dialog('menu','对战菜单',`<p>${game.code?'离开后本局将交由 AI 接管。':game.save?esc(game.saveError||'离开后可以从当前层入口继续。'):'离开后本局进度将丢失。'}计时不会暂停。</p>`,btn('settings','设置')+btn('home','退出对战')+btn('close','继续','gold'))
      break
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
    case 'create':grade='';showArt=demo=false;connect('create',{mode:key,count:key==='tower'?3:key==='2v2'?4:count,limits});break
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
    case 'charge':submit([1,-1,-1,0]);break
    case 'confirm':if(choice)submit(choice);break
    case 'cancel':aim=null;drawField();controls();break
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
for(const key of ['pointerup','pointercancel','pointermove'])root.addEventListener(key,cancelHold)
addEventListener('blur',cancelHold)
root.addEventListener('click',event=>{
  const button=event.target.closest('button[data-do]')
  if(!button||button.disabled||(modal&&!overlay.contains(button)))return
  sound('ui_click')
  if(button.classList.contains('unit')&&event.target.closest('.flags'))return inspect(Number(button.dataset.id),true)
  Promise.resolve(command(button.dataset.do)).catch(e=>{console.error(e);toast('暂时无法加载，请重试')})
})
root.addEventListener('input',event=>{
  const el=event.target
  if(el.dataset.pref){
    pref[el.dataset.pref]=Number(el.value)
    persist()
    if(el.dataset.pref==='music')track(music.dataset.track||'crossing')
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
  if(['1','2','3'].includes(event.key))document.querySelectorAll('.hand')[Number(event.key)-1]?.click()
  else if(event.code==='Space'){event.preventDefault();$('.charge')?.click()}
})
if(sessionStorage.ajokeResume){
  dialog('resume','继续对战','<p>有一场尚未结束的联机对战。</p>',btn('home','返回主菜单')+btn('resume','重新连接','gold'))
}
