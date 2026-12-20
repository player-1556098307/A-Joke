import {readFileSync} from 'node:fs'
import vm from 'node:vm'

const elements = {}, handlers = {}, timers = new Map()
let now = 0, nextId = 0
const localStorage = {getItem() {return null}}
const context = vm.createContext({localStorage, sessionStorage:{}, Audio:class {}, performance:{now:()=>now},
  document:{querySelector:s=>elements[s]??={style:{setProperty(){}},addEventListener(k,fn){handlers[k]=fn},replaceChildren(){}}},
  innerWidth:960,innerHeight:540,setInterval(){},addEventListener(){},
  setTimeout(fn,ms){timers.set(++nextId,{fn,ms});return nextId},clearTimeout(id){timers.delete(id)}})
const run = code=>vm.runInContext(code,context)
run(readFileSync(new URL('../browser/game.js',import.meta.url),'utf8'))
run('const renderControls=controls;track=sound=drawField=controls=animate=float=()=>{}')
const receive = (event,data)=>run('receive('+JSON.stringify([event,data])+')')
function check(ok,label) {
  if(!ok){console.error('FAIL:',label);process.exitCode=1}
}
receive('start',{seat:0,mode:'tower',save:'shared',save_owner:'current'})
run('game.players=[{id:0,label:"凯",hp:2,energy:0},{id:1,label:"卡斯特",shield:-1}]')
check(run('flags(player(1)).includes("圣盾")'),'23: one-hit shield visible')
check(run('flags({shield:0})==="" && flags({shield:2}).includes("盾×2")'),'23: normal shield states')
receive('12',{type:'hp_payment',player_id:0,hp:1,energy:1})
check(run('player(0).hp===1 && player(0).energy===1'),'23: blood payment updates HP and energy')
receive('12',{type:'skill',logs:[{attacker_id:0,target_id:1,skill_name:'夕象',result:{remaining_shield:0}}]})
receive('12',{type:'charge',player_id:0,energy:0})
check(run('logs.length===1 && !flags(player(1)).includes("圣盾")'),'23: consumed shield and no false gather')
receive('12',{type:'charge',player_id:0,energy:2})
check(run('logs.length===1 && player(0).energy===2'),'23: energy sync alone is silent')
receive('12',{type:'gather',player_id:0,amount:2})
check(run('logs.length===2 && logs[1].includes("聚气")'),'23: actual gathering shown once')
receive('12',{type:'skill',logs:[{attacker_id:0,target_id:1,skill_name:'千鸟',result:{counter_immune:true,turns:0}}]})
check(run('logs.at(-1).includes("免疫控制")'),'parried control is logged as immune')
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
receive('12',{type:'ftg_swap',swapper_id:1,swapped_id:0})
receive('12',{type:'counter_triggered',target_id:1,attacker_id:0})
receive('12',{type:'eliminated',player_id:1})
check(run('game.order[0]===1 && player(1).alive===false'),'swapped seats and elimination visible')
check(run('cues.join(",")==="skill,teleport,shield,eliminate"'),'network cues once per event')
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
if(!process.exitCode)console.log('Browser events OK')
