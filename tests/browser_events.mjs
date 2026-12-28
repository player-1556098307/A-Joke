import {readFileSync} from 'node:fs'
import vm from 'node:vm'

const elements = {}, handlers = {}, timers = new Map()
let now = 0, nextId = 0
const localStorage = {getItem() {return null}}
const context = vm.createContext({localStorage, sessionStorage:{}, Audio:class {}, performance:{now:()=>now},
  document:{documentElement:{clientWidth:844,clientHeight:390},head:{insertAdjacentHTML(){}},addEventListener(){},querySelector:s=>elements[s]??={style:{setProperty(k,v){this[k]=v}},addEventListener(k,fn){handlers[k]=fn},replaceChildren(){},removeAttribute(){}}},
  innerWidth:926,innerHeight:428,setInterval(){},addEventListener(k,fn){handlers[k]=fn},
  setTimeout(fn,ms){timers.set(++nextId,{fn,ms});return nextId},clearTimeout(id){timers.delete(id)}})
const run = code=>vm.runInContext(code,context)
run('window=globalThis')
for(const file of ['record.js','return_order.js','return_ink.js','ink_health.js','game.js'])run(readFileSync(new URL('../browser/'+file,import.meta.url),'utf8'))
run('const renderControls=controls,playMove=animate;track=sound=drawField=controls=animate=float=()=>{}')
const receive = (event,data)=>run('receive('+JSON.stringify([event,data])+')')
function check(ok,label) {
  if(!ok){console.error('FAIL:',label);process.exitCode=1}
}
check(run('Math.abs(parseFloat(root.style.width)*root.style["--scale"]-844)<.01 && root.style["--scale"]===390/540'),'phone layout ignores the unscaled board overflowing the viewport')
Object.assign(context.document.documentElement,{clientWidth:960,clientHeight:540})
handlers.resize()
check(run('root.style.width==="960px" && root.style["--scale"]===1'),'resizing restores the desktop layout')
receive('start',{seat:0,mode:'tower',save:'shared',save_owner:'current'})
run('game.players=[{id:0,label:"凯",hp:2,energy:0},{id:1,label:"卡斯特",shield:-1}]')
const actor={style:{left:'34%'}},target={style:{left:'16%'}}
const sprite={parentElement:actor,style:{setProperty(k,v){this[k]=String(v)},removeProperty(k){delete this[k]}}}
elements['#p0']=actor
elements['#p1']=target
elements['#p0 .sprite']=sprite
context.conditions=JSON.parse(readFileSync(new URL('../data/battle_status.json',import.meta.url),'utf8'))
run('catalog={conditions,moves:{cast:[3,5,0],attack:[3,4,0]}};animate=playMove')
const shield={attacker_id:0,target_id:1,skill_name:'加护',effect_type:1,result:{}}
receive('12',{type:'skill',logs:[{...shield,target_id:0},shield,{...shield,target_id:0}]})
check(sprite.style['--flip']==='-1','support faces the first external target even when effects include self')
target.style.left='84%'
timers.get(sprite.step).fn()
check(sprite.style['--flip']==='-1','regrouping keeps the release facing')
timers.get(sprite.step).fn()
check(sprite.style['--flip']==null,'recovery releases the facing override')
run('playMove(0,"attack",1)')
check(sprite.style['--flip']==='1','attack faces a right-hand target')
run('playMove(0,"cast",0)')
check(sprite.style['--flip']==null,'casting on self clears a previous facing override')
run('animate=()=>{};logs=[]')
check(run('flags(player(1)).includes("圣盾")'),'23: one-hit shield visible')
check(run('flags({shield:0})==="" && flags({shield:2}).includes("盾×2")'),'23: normal shield states')
check(run('defense({invincible:true,shield_absorbed:2})==="无敌" && defense({clone_destroyed:true})==="分身挡伤"'),'guard outcome precedence')
run(`function testSeals(p){
  const state={querySelectorAll:()=>[]}
  drawBadges(state,p,statusList(p))
  return state
}`)
for(const [shield,visible] of [[-1,3],[1,3],[12,3],[123,2]]){
  const {innerHTML,items}=run(`testSeals({ftg_marked_by:[1],jiedu_by:[2],paralyze:2,shield:${shield}})`)
  check((innerHTML.match(/data-i="\d+"/g)||[]).length===visible && innerHTML.includes('data-i="more"') && innerHTML.includes(`>+${4-visible}</span>`),'footprint overflow count for shield '+shield)
  check(items.slice(0,visible).some(it=>it.field==='paralyze_turns') && items[visible].field===(visible===2?'ftg_marked_by':'jiedu_by'),'control and shield precede overflow without losing the first hidden status')
}
for(const [x,y,w,n,top,gap] of [[.39,.367,94,8,64,2],[.38,.7,109,8,230,2],[.5,.704,118,7,228,2],[.338,.367,100,6,62,2],[.337,.694,150,4,178,5]]){
  const a=run(`badgeLayout([${x},${y},${w}],960,${n})`)
  check(Math.abs(a.tag+y*540-w-47-top)<.01&&a.gap===gap,'nameplate and foot have separate anchors for '+n+' players')
  check(a.dx+x*960===Math.round(x*960-w/2)+Math.round(w/2)&&a.dy+y*540===Math.round(y*540),'foot aligned to native pixel grid for '+n+' players')
}
check(run('statusList({shield:-1})[0].icon===30 && statusList({shield:2})[0].icon===2'),'holy and ordinary shields use different colored sigils')
const ink=readFileSync(new URL('../assets/sky/court/return_sigils.svg',import.meta.url),'utf8')
for(const {field,icon} of [...context.conditions.items,{...context.conditions.singleShield,field:'holy'}]){
  const x=icon%context.conditions.columns*32,y=Math.floor(icon/context.conditions.columns)*32
  const badge=run('sigil('+JSON.stringify({field,icon})+')')
  check(badge.includes(`viewBox="${x} ${y} 32 32"`)&&badge.includes('return_sigils.svg#'+field+'"')&&ink.includes(`id="${field}" transform="translate(${x} ${y})"`),'matched vector tile '+field)
}
check(run('statusList({ftg_marked_by:[0,1]})[0].amount==="2 名施术者" && statusList({fury_marks:3})[0].amount==="3 层"'),'meter units distinguish sources from stacks')
check(run('InkHealth.meter(.5,8).includes("--hp:6.25%") && InkHealth.meter(2,8).includes("meter low") && !InkHealth.meter(2.25,8).includes("meter low")'),'exact life fraction and inclusive critical threshold')
check(run('InkHealth.meter(.25,16,152).includes("--hp:1.5625%") && InkHealth.meter(15.75,16,152).includes("15.75<small><i>/</i>16</small>")'),'quarter health and double digit totals stay exact')
check(run('InkHealth.meter(8,20,152).includes("--step:25%") && InkHealth.meter(8,20,186).includes("--step:5%") && InkHealth.meter(8,20).includes("--step:5%")'),'use five-point ticks only on crowded bars')
check(run('[15.75,15.5,10,.25,0].every(hp=>InkHealth.meter(hp,16,152).includes("--reserve:54px")) && InkHealth.meter(0,8,152).includes("--reserve:54px") && InkHealth.meter(0,16,152).includes("low empty")'),'changing fractions keep the same track length and zero leaves no fill')
check(run('InkHealth.meter(8,16,152).includes("--tick:3px") && InkHealth.meter(8,8,152).includes("--tick:4px")'),'crowded tracks use shorter minor ticks')
check(run('InkHealth.meter(8,16,152,.7).includes("--step:31.25%") && InkHealth.meter(8,16,152,1.4).includes("--step:6.25%")'),'high density screens keep individual marks at the same viewport size')
check(run('InkHealth.label("宇智波佐助",12,"友",152).includes("ally") && InkHealth.label("<敌人>",101,"敌",186).includes("&lt;敌人&gt;")'),'team badges remain distinct and names remain text')
run('player(0).hero="minato";player(0).max_hp=8;player(0).control=0')
for(const marks of [0,1,3,12]){
  receive('12',{type:'ftg_marks_changed',player_id:0,marks})
  const info=run('ticket(player(0))')
  check(info.includes('苦无<b>'+marks+'</b>') && info.includes('stock spent')===(marks===0),'stock amount and depleted state '+marks)
}
run('delete player(0).hero;delete player(0).ftg_marks')
check(run('ticket({...player(0),alive:true,control:0}).includes("手动<svg") && ticket({...player(0),alive:true,control:1}).includes("自动出拳</button>")'),'the manual switch shows arrows and longer labels keep the full button')
run('modal="peek"')
check(run('!blocksPlay()'),'reading a status does not block a hand or targeting action')
let charges=0
elements['.charge']={click(){charges++}}
function pressSpace(focus){
  handlers.keydown({key:' ',code:'Space',target:{matches:()=>false,closest:s=>s.split(',').includes(focus)},preventDefault(){}})
}
for(const focus of ['.flags','.status-peek','.stock'])pressSpace(focus)
check(charges===0,'space activates a focused seal, detail or stock without issuing a charge')
pressSpace('body')
check(charges===1,'space away from status controls still charges')
run('closeDialog()')
check(run(`testSeals({shield:32}).innerHTML.includes('data-digits="2">32</b>') && !testSeals({shield:-1}).innerHTML.includes('<b ')`),'shield stacks and invulnerability stay distinct')
check(run('flags({glory_charge:2,energy:0}).includes("荣耀 · 2/4") && flags({glory_charge:4,glory_unlocked:true}).includes("荣耀 · 已解锁")'),'glory progress is independent of energy')
check(run('InkHealth.meter(15.75,16).includes("15.75/16")'),'fractional health keeps its denominator')
check(run('flags({delayed_dmg:[{damage:2,trigger_in:1,attacker_id:0},{damage:1,trigger_in:2}]},true).includes("来源未知")'),'delayed damage preserves missing origin')
check(run('!testSeals({ftg_marks:3}).innerHTML && !!testSeals({ftg_marked_by:[1]}).innerHTML'),'inventory and hostile marks use separate positions')
receive('12',{type:'ftg_mark_applied',target_id:1,attacker_id:0})
receive('12',{type:'ftg_mark_applied',target_id:1,attacker_id:2})
receive('12',{type:'jiedu_applied',target_id:1,attacker_id:3})
check(run('flags(player(1)).includes("飞雷神×2") && flags(player(1)).includes("解")'),'both mark types and counts visible')
run('inspect(1)')
check(['飞雷神标记','1 号','3 号','【解】','4 号'].every(s=>elements['#modal'].innerHTML.includes(s)),'inspect each mark source')
run('closeDialog();aim={targets:[1]}')
run('const showPeek=peek;peek=(p,index)=>{modal="peek";globalThis.seen=[p.id,index]}')
handlers.click({target:{closest:()=>({dataset:{do:'badge:1',status:'1'}})}})
check(run('modal==="peek" && aim.targets[0]===1 && seen.join()==="1,1"'),'mark inspection keeps target selection open')
run('peek=showPeek')
run('closeDialog();aim=null')
receive('12',{type:'ftg_dodge',player_id:0,attacker_id:1})
check(run('player(1).ftg_marked_by?.join()==="2" && player(1).jiedu_by?.join()==="3"'),'dodge spends one mark only')
receive('15',{ticket:3,kind:'ftg',args:[1,[],true],remaining:5,actor:0})
check(run('options[0][0]===2') && elements['#modal'].innerHTML.includes('闪避'),'zero energy can dodge without a swap target')
run('closeDialog()')
receive('12',{type:'hp_payment',player_id:0,hp:1,energy:1})
check(run('player(0).hp===1 && player(0).energy===1'),'23: blood payment updates HP and energy')
receive('12',{type:'skill',logs:[{attacker_id:0,target_id:1,skill_name:'夕象',result:{remaining_shield:0}}]})
receive('12',{type:'charge',player_id:0,energy:0})
check(run('logs.length===1 && !flags(player(1)).includes("圣盾")'),'23: consumed shield and no false gather')
receive('12',{type:'charge',player_id:0,energy:2})
check(run('logs.length===1 && player(0).energy===2'),'23: energy sync alone is silent')
receive('12',{type:'gather',player_id:0,amount:2})
check(run('logs.length===2 && logs[1].text.includes("聚气") && logs[1].kind==="charge"'),'23: actual gathering shown once')
receive('12',{type:'skill',logs:[{attacker_id:0,target_id:1,skill_name:'千鸟',result:{counter_immune:true,turns:0}}]})
check(run('logs.at(-1).text.includes("免疫控制") && logs.at(-1).result==="免疫"'),'parried control is logged as immune')
run('player(1).hp=6')
receive('12',{type:'nine_tails_attack',stage:1,player_id:0,damage:.5,target_ids:[1],hp_updates:{1:5}})
check(run('player(1).hp===5'),'nine tails uses actual HP after mitigation')
run('const cues=[];sound=key=>cues.push(key)')
const snapshot={ticket:4,kind:'hiroari',round:1,phase:9,remaining:10,seats:[0,1],
  players:[{id:0,label:'止水',alive:true,shield:2},{id:1,label:'水门',alive:true}]}
const prompt={ticket:4,kind:'hiroari',args:[[1]],remaining:9,actor:0}
receive('13',snapshot)
receive('15',prompt)
const originalDeadline=run('deadline')
now=6500
run('command("decide:0")')
check(run('deadline')===originalDeadline && run('picks.length===1'),'R19: a local pick does not restart the clock')
receive('16',{pid:0,mode:1,delegated:false})
check(run('modal==="decision" && decision.kind==="hiroari"'),'R20: late control acknowledgement keeps decision open')
receive('13',snapshot)
receive('15',prompt)
check(run('picks.length===1 && picks[0]===1'),'repeated decision preserves existing target picks')
receive('15',{...prompt,ticket:5})
check(run('picks.length===0'),'fresh ticket starts a new choice')
receive('12',{type:'skill',logs:[{attacker_id:0,target_id:0,skill_name:'神盾',effect_type:1,result:{shield_value:1,total_shield:3}}]})
check(run('player(0).shield===3'),'shield total is authoritative')
run('let instantMove=false;drawField=blink=>{instantMove=!!blink}')
receive('12',{type:'ftg_swap',swapper_id:1,swapped_id:0})
check(run('instantMove'),'flying thunder swaps seats without crossing the other nameplates')
receive('12',{type:'counter_triggered',target_id:1,attacker_id:0})
receive('12',{type:'eliminated',player_id:1})
check(run('!instantMove'),'normal elimination still interpolates positions')
check(run('game.order[0]===1 && player(1).alive===false'),'swapped seats and elimination visible')
check(run('cues.join(",")==="shield,teleport,shield,eliminate"'),'network cues once per event')
run('catalog.elements={"千鸟":"spark"}')
check(run('skillCue([{skill_name:"千鸟"}])==="spark" && skillCue([{effect_type:4}])==="heal"'),'elemental and healing cues')
check(run('skillCue([{skill_name:"普攻",result:{knockdown_turns:1,counter_immune:true}}])==="attack"'),'immune to knockdown')
receive('12',{type:'backtrack_performed'})
receive('12',{type:'tower_blessing_triggered',player_id:0,blessing_name:'涅槃'})
check(run('cues.slice(-2).join(",")==="rewind,revive"'),'backtrack and resurrection')
// 服务器在选奖时重连依次补发楼层、手牌、刚结束的战斗帧。
run('catalog={blessings:{}};crop=()=>""')
receive('67',{floor:1,enemy_name:'敌人',buffs_per_player:[[],[]],choosing_rewards:true})
const offer={floor:1,player_index:0,remaining:17,choices:[{id:'regen',name:'回生',desc:'测试'}]}
receive('63',offer)
const rewardDeadline=run('deadline')
receive('13',{...snapshot,phase:13,kind:'',round:4,remaining:0,ticket:10})
check(run('deadline')===rewardDeadline && run('modal==="reward" && frame.round===4'),'battle replay preserves reward deadline and updates roster')
check(elements['#phase'].textContent==='选择祝福','reward stage survives battle replay')
receive('63',{...offer,floor:2})
check(run('deadline')===rewardDeadline && run('reward.floor===1'),'ignore offer from another floor')
receive('64',{player_index:0,buff:offer.choices[0]})
check(run('reward===null && deadline===0'),'confirmed reward releases its timer')
const reason = '本层进度未保存'
receive('62',{floor:2,buffs_per_player:[],enemy_name:'敌人',save_error:reason})
check(elements['#toast'].textContent.includes(reason),'24: failed checkpoint shown at floor start')
run('command("menu")')
check(elements['#modal'].innerHTML.includes(reason),'24: menu warns about unsaved progress')
receive('65',{floor:2,stats:{0:{char_name:'鸣人',win_count:1,damage_dealt:0.5,damage_taken:3.75,healing:1.25}},victory:false,save_error:'结算未保存'})
check(elements['#screen'].innerHTML.includes('结算未保存') && localStorage.towerKey==='shared','24: finish failure leaves checkpoint accessible')
check(elements['#screen'].innerHTML.includes('<span>0.5</span><span>3.75</span><span>1.25</span>'),'tower totals keep fractional damage and healing')
receive('start',{seat:0,mode:'tower',code:'TEST01',token:'temporary'})
run('catalog.icons={};catalog.labels={};controls=renderControls')
for(const kind of ['gesture','palm','tiebreak']){
  receive('10',{...snapshot,kind,participants:[0,1],candidates:[0,1],decided:[]})
  const cards=elements['#controls'].innerHTML
  check((cards.match(/<kbd>/g)||[]).length===(kind==='palm'?2:3) && cards.includes('class="health"'),'hand keys and player health '+kind)
  if(kind==='palm')check(cards.includes('<kbd>1</kbd>手心') && cards.includes('<kbd>2</kbd>手背'),'hand shortcuts match their on-screen order')
  receive('14',{player_id:0,ticket:3})
  check(run('frame.decided.length===0'),'R21: stale decision ignored '+kind)
  receive('16',{pid:0,mode:1,delegated:false})
  receive('14',{player_id:0,ticket:4})
  receive('14',{player_id:0,ticket:4})
  receive('16',{pid:0,mode:0,delegated:false})
  check(!elements['#controls'].innerHTML.includes('data-do="hand:') && run('frame.decided.length===1'),'R21: manual mode cannot resubmit '+kind)
}
receive('10',{...snapshot,kind:'action',phase:8,ticket:6,winner_id:0,skills:[{name:'普攻',description:'test',issue:'',targets:[1]}]})
handlers.pointerdown({target:{closest:()=>({dataset:{do:'skill:0'}})}})
const queued=[...timers.values()].find(t=>t.ms===480)
receive('10',{phase:9,kind:'',ticket:7,round:1,remaining:0})
receive('15',{ticket:8,kind:'bell',args:[1],remaining:3,actor:0})
queued.fn()
check(run('modal==="decision" && decision.kind==="bell"'),'R20: expired hold cannot displace new prompt')
receive('resume_failed',{retryable:true,message:'暂忙'})
check(run('!!sessionStorage.ajokeResume && modal==="connect"'),'R01: temporary failure keeps token')
receive('resume_failed',{retryable:false,message:'已过期'})
check(run('!sessionStorage.ajokeResume && modal==="expired"'),'R01: expired token clears only terminal session')
run('catalog={conditions}; game={seat:0,players:[{id:0,name:"水门"},{id:1,name:"佐助"},{id:2,name:"鸣人"}]}')
const effects=run('flags({delayed_dmg:[{damage:2,trigger_in:1,attacker_id:0},{damage:1,trigger_in:2,attacker_id:2},{damage:.5,trigger_in:2}]},true)')
check(['1 号 我','3 号 鸣人','来源未知'].every(t=>effects.includes(t)),'delayed damage retains separate sources and old records')
run('let resultsCount=0;results=()=>resultsCount++;globalThis.Court3D={enabled:true,finish(){return true}};frame={round:5};game.players[0].alive=true;game.players[1].alive=true;game.players[2].alive=true;game.strikes=new Map([[1,{source:0,target:1,round:5}]])')
receive('12',{type:'eliminated',player_id:1})
receive('12',{type:'eliminated',player_id:2})
receive('40',{winner_id:0,match_record:{}})
check(run('resultsCount===1 && !game.ending'),'delayed end never claims the first elimination')
run('game.strikes.get(1).out=true;frame.round=6')
receive('40',{winner_id:0,match_record:{}})
check(run('resultsCount===2 && !game.ending'),'late result cannot show a previous-round strike')
run('logs=[];frame.round=9;game.players=[{id:0,label:"波风水门"},{id:1,label:"波风水门"},{id:2,label:"佐助"}]')
run('skillRecord({attacker_id:1,target_id:2,skill_name:"飞雷神",result:{damage_dealt:0.5,remaining_hp:5.5,ftg_marked:true}})')
check(run('logs[0].result==="−0.5" && logs[0].extra.includes("5.5") && logs[0].extra.includes("飞雷神标记")'),'half damage and remaining HP stay distinct')
run('skillRecord({attacker_id:0,target_id:0,skill_name:"治疗",result:{heal_amount:.5}})')
run('skillRecord({attacker_id:2,target_id:2,skill_name:"仲夏夜之梦",effect_type:51,result:{total_shield:3,shield_value:3}})')
check(run('logs[1].kind==="heal" && logs[1].result==="+0.5" && logs[2].result==="+3 盾"'),'healing and effect 51 results')
run('const makeBook=filter=>CombatReport({entries:logs,team:game.players,filter,face:()=>"",hand:()=>"",escape:esc,action:"report"})')
check(run('!makeBook(0).includes("−0.5") && makeBook(1).includes("−0.5") && makeBook(2).includes("−0.5")'),'report filters use seats, including targets, even with two identical characters')
run('reveal({winners:[1],choices:{0:false,1:true,2:false}},true);reveal({gestures:{0:4,1:0,2:4},result:{winners:[1]}},false)')
check(run('logs.length===4 && logs[3].gestures.length===3 && logs[3].result==="行动权"'),'solo palm winner receives a single report row')
check(run('makeBook(0).includes("未晋级") && !makeBook(1).includes("未晋级") && logs.at(-1).text.includes("2 号 波风水门")'),'filtered throw belongs to the selected seat, even with duplicate names')
run('catalog.markCosts={"飞雷神":1}')
check(run('costLabel({name:"飞雷神",cost:0})==="1标记" && costLabel({name:"普通技能",cost:2})==="2 气"'),'targeting and skill cards identify the mark resource independently of energy')

// 增量事件和权威帧可同批到达。只推移画面上的生命，票号、实际生命立即生效。
now=0
timers.clear()
run(`game={seat:0,floor:1,players:[{id:0,hp:2,max_hp:8},{id:1,hp:10,max_hp:10}]}
  page="battle";frame={phase:9,round:1};pref.speed=1;controls=battleCall=()=>{}
  Court3D.cast=()=>({});catalog.contacts={"魔法":660};catalog.tiers={"魔法":3}
  const shown=id=>game.heldHP?.get(id)?.hp??player(id).hp`)
receive('12',{type:'counter_triggered',target_id:1,attacker_id:0,attacker_hp:3})
const castRow={attacker_id:0,target_id:1,skill_name:'魔法',effect_type:0}
receive('12',{type:'skill',logs:[
  {...castRow,result:{damage_dealt:1,remaining_hp:9,lifesteal_heal:1,counter_stance_triggered:true,counter_damage:1}},
  {...castRow,result:{damage_dealt:2,remaining_hp:7,lifesteal_heal:1}}]})
receive('10',{phase:12,round:1,ticket:92,players:[{id:0,hp:3,max_hp:8},{id:1,hp:7,max_hp:10}]})
check(run('shown(0)===2 && shown(1)===10 && player(0).hp===3 && frame.ticket===92'),'a full frame preserves pending health without delaying the new ticket')
for(const [ms,hp0,hp1] of [[660,3,9],[754,2,9],[778,3,7]]){
  now=ms
  for(const [id,event] of [...timers])if(event.ms<=ms){timers.delete(id);event.fn()}
  check(run(`shown(0)===${hp0} && shown(1)===${hp1}`),'drain and counter land in order at '+ms)
}
check(run('game.heldHP.size===0'),'last contact clears displayed health')
run('holdHealth(player(1),6,274)')
receive('10',{phase:12,round:1,ticket:93,players:[{id:0,hp:3,max_hp:8},{id:1,hp:4,max_hp:10}]})
check(run('shown(1)===4 && !game.heldHP.has(1) && frame.ticket===93'),'authoritative bonus damage corrects a missing follow-up packet')
run('holdHealth(player(1),0,274)')
receive('10',{phase:12,round:1,ticket:94,players:[{id:0,hp:3,max_hp:8},{id:1,hp:1,max_hp:10}]})
check(run('shown(1)===4 && player(1).hp===1'),'survival does not reveal the rescue before contact')
for(const [id,event] of [...timers])if(event.ms<=274){timers.delete(id);event.fn()}
check(run('shown(1)===1 && game.heldHP.size===0'),'a corrected old timer never overwrites the rescue')
const clips=[]
context.Audio=class {
  constructor(file){this.src='https://example.invalid/'+file;clips.push(file)}
  play(){return Promise.resolve()}
  pause(){}
}
run(`stopVoice();pref.voice=55
  catalog.lines=['sakura_fy_lose','edohashirama_intro','hashirama_win','naruto_vs_sasuke','naruto_intro','naruto_shadow_clone','zeus_lose']
  catalog.cast={edohashirama:'hashirama'}
  catalog.openers={naruto:{cue:'vs_sasuke',ally:false,others:['sasuke']}}
  game.seat=0;game.choosingRewards=false;game.players=[{id:0,hero:'naruto',team:1,alive:true},{id:1,hero:'sasuke',team:2,alive:true}]
  line('sakura_fy','lose',true);line('edohashirama','intro',true);line('edohashirama','win',true)
  greet(player(0),game.players,null)`)
check(clips.join(',')==='vo_sakura_fy_lose.mp3,vo_edohashirama_intro.mp3,vo_hashirama_win.mp3,vo_naruto_vs_sasuke.mp3','form-specific, shared and opponent voices')
receive('12',{type:'voice',player_id:0,actor:'naruto',cue:'shadow_clone'})
check(clips.length===4,'a skill does not interrupt a greeting')
run('speech.onended()');now+=4100
receive('12',{type:'voice',player_id:1,actor:'naruto',cue:'shadow_clone'})
check(clips.length===4,'a remote actor does not claim the local voice channel')
receive('12',{type:'voice',player_id:0,actor:'naruto',cue:'shadow_clone'})
check(clips.at(-1)==='vo_naruto_shadow_clone.mp3','plays the resolved move')
run("line('zeus','lose',true);line('edohashirama','win',true)")
check(clips.at(-1)==='vo_zeus_lose.mp3','boss loss has priority')
run("stopVoice();pref.voice=0;line('sakura_fy','lose',true)")
check(clips.length===6,'muted voice stays silent')
if(!process.exitCode)console.log('Browser events OK')
