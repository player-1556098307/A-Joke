// node tests/browser_rooms.mjs [ws://127.0.0.1:17779]
import assert from 'node:assert/strict'
const url = process.argv[2] || 'ws://127.0.0.1:17779'
const peers = []
async function connect(first) {
  const socket = new WebSocket(url)
  peers.push(socket)
  const send = (op, body = {}) => socket.send(JSON.stringify({op, ...body}))
  const queue = []
  const it = {send, close:()=>socket.close(), wait: async (type, test = () => true) => {
    const end = Date.now() + 12000
    while (Date.now() < end) {
      const index = queue.findIndex(([t, d]) => t === type && test(d))
      if (index >= 0) return queue.splice(index, 1)[0][1]
      await new Promise(resolve => setTimeout(resolve, 25))
    }
    throw Error('Timeout waiting for ' + type + ', received ' + queue.map(([t]) => t))
  }}
  socket.onmessage = event => {
    const data = JSON.parse(event.data)
    if (data[0] === 'error') throw Error(data[1].message)
    queue.push(data)
  }
  await new Promise((resolve, reject) => { socket.onopen = resolve; socket.onerror = reject })
  send(first.op, first)
  return it
}
function submit(p, f, values) {
  p.send('input', {ticket:f.ticket, kind:f.kind, values})
}
async function terminalRejoin() {
  const host = await connect({op:'create',mode:'ffa',count:2})
  const code = (await host.wait('room')).room_code
  const guest = await connect({op:'join',code})
  await guest.wait('room')
  for(const p of [host,guest])p.send('select',{id:'naruto'})
  guest.send('ready')
  await host.wait('room',r=>r.slots[0].character && r.slots[1]?.is_ready)
  host.send('start')
  const session = await guest.wait('start')
  await guest.wait('13')
  let prompt = await host.wait('13')
  while(true) {
    submit(host,prompt,[1])
    submit(guest,prompt,[2])
    const action = await host.wait('10',f=>f.kind==='action')
    const attack = action.players[0].energy>0
    const last = attack && action.players[1].hp<=1
    if(last){
      guest.close()
      await host.wait('21')
    }
    submit(host,action,attack?[2,0,1,0]:[1,-1,-1,0])
    if(last)break
    prompt = await host.wait('10',f=>f.kind==='gesture')
  }
  const result = await host.wait('40')
  await new Promise(resolve=>setTimeout(resolve,3100))
  const resumed = await connect({op:'resume',...session})
  assert.equal((await resumed.wait('13')).players[1].alive,false)
  assert.deepEqual(await resumed.wait('40'),result)
  const missing = await connect({op:'resume',...session,code:'000000'})
  assert.match((await missing.wait('resume_failed')).message,/过期/)
  console.log('Web terminal reconnect and missing room OK')
}
// 双人房按真实票号提交手势和行动，结果从下一帧读取。
const passives = ['巡礼','湖之加护','乐园妖精']
async function duel(firstId, secondId) {
  const host = await connect({op:'create',mode:'ffa',count:2,nick:'alpha'})
  const code = (await host.wait('room')).room_code
  const guest = await connect({op:'join',code,nick:'beta'})
  await guest.wait('room')
  host.send('select',{id:firstId})
  guest.send('select',{id:secondId})
  guest.send('ready')
  await host.wait('room',r=>r.slots[0].character && r.slots[1]?.is_ready)
  host.send('start')
  const players = [host,guest]
  let first = await host.wait('13')
  await guest.wait('13')
  let round = 1
  const next = () => host.wait('10',f=>f.kind==='gesture' && f.round===round)
  async function play(winner, {skill,project,glory,bell,forced} = {}) {
    const prompt = first || await next()
    first = null
    for (const id of prompt.participants) submit(players[id],prompt,[winner===id ? 1 : 2])
    if (project !== undefined) {
      const offer = await host.wait('15',d=>d.kind==='project')
      assert.ok(offer.options.every(opt=>!passives.includes(opt[2])))
      const picked = offer.options.find(opt=>opt[2]===project)
      if (project) assert.ok(picked,project)
      submit(host,offer,project ? picked.slice(0,2) : [-1,''])
    }
    if (glory !== undefined) submit(host,await host.wait('15',d=>d.kind==='glory'),[glory])
    const actor = (glory || forced) ? 0 : winner
    const action = await players[actor].wait('10',f=>f.kind==='action' && f.round===round)
    assert.equal(action.winner_id,actor)
    if (skill) {
      const move = action.skills.find(k=>k.name===skill)
      assert.ok(move,skill)
      assert.equal(move.issue,'',skill)
      submit(players[actor],action,[2,move.index,move.targets.length ? 1-actor : -1,move.hp])
    } else {
      submit(players[actor],action,[1,-1,-1,0])
    }
    if (bell) submit(host,await host.wait('15',d=>d.kind==='bell'),[true])
    round++
    return action
  }
  return {play,next,close:()=>players.forEach(p=>p.close())}
}

async function skillRules() {
  const counter = await duel('hashirama','sasuke')
  await counter.play(0)
  await counter.play(0,{skill:'普攻',bell:true})
  await counter.play(1)
  await counter.play(1)
  await counter.play(1,{skill:'千鸟'})
  const [guard,attacker] = (await counter.next()).players
  assert.deepEqual([guard.hp,guard.paralyze,guard.energy,attacker.hp],[9,0,1,4])
  counter.close()
  console.log('Web counter OK')

  const glory = await duel('izuna','sasuke')
  await glory.play(1)
  await glory.play(1)
  for (let i=0;i<4;i++) {
    if (i===2) await glory.play(0,{skill:'普攻'})
    const state = (await glory.play(0)).players[0]
    assert.equal(state.glory_charge,i)
  }
  await glory.play(1,{skill:'千鸟',glory:false})
  const locked = (await glory.play(1)).players[0]
  assert.deepEqual([locked.energy,locked.paralyze,locked.glory_unlocked],[3,1,true])
  const taken = await glory.play(1,{glory:true})
  assert.deepEqual([taken.winner_id,taken.players[0].energy,taken.players[0].glory_charge,taken.players[1].hp],[0,3,0,3])
  glory.close()
  console.log('Web glory OK')

  const emiya = await duel('emiya','caster')
  await emiya.play(0)
  const projected = await emiya.play(0,{project:'Around Caliburn'})
  assert.ok(projected.skills.some(k=>k.name==='Around Caliburn'))
  await emiya.play(0,{project:null})
  await emiya.play(0,{project:null})
  await emiya.play(0,{skill:'无限剑制',project:null})
  const forced = await emiya.play(1,{forced:true})
  assert.equal(forced.players[0].binding_field_turns,5)
  assert.equal(forced.players[0].binding_field_force_win,0)
  assert.ok(forced.skills.every(k=>!passives.includes(k.name)))
  emiya.close()
  console.log('Web projection and binding field OK')

  const naruto = await duel('naruto_fy','sasuke')
  await naruto.play(0)
  await naruto.play(0)
  await naruto.play(0,{skill:'影分身'})
  await naruto.play(0,{skill:'影分身'})
  await naruto.play(0)
  const charge = (await naruto.play(0,{skill:'螺旋手里剑'})).players[0]
  assert.deepEqual([charge.clone,charge.energy],[2,3])
  assert.equal((await naruto.play(0)).players[1].knockdown,1)
  assert.equal((await naruto.next()).players[1].knockdown,0)
  naruto.close()
  console.log('Web clones and knockdown OK')
}

try {
  const solo = await connect({op:'solo', mode:'classic', id:'naruto', count:1})
  const first = await solo.wait('10', f=>f.kind === 'gesture')
  assert.equal(first.players.length, 2)
  submit(solo,first,[1])
  await solo.wait('11')
  const tower = await connect({op:'solo',mode:'tower',id:'minato',allies:['sasuke']})
  const {save:key,save_owner:owner} = await tower.wait('start')
  assert.equal((await tower.wait('62')).floor, 1)
  const reloaded = await connect({op:'solo',mode:'tower',save:key,resume:true})
  assert.notEqual((await reloaded.wait('start')).save_owner,owner)
  await tower.wait('superseded')
  assert.equal((await reloaded.wait('62')).floor, 1)
  console.log('solo and tower checkpoint OK')
  const host = await connect({op:'create', nick:'QA1', mode:'ffa', count:5})
  const code = (await host.wait('room')).room_code
  const party = [host]
  for (let i=1; i<5; i++) {
    const peer = await connect({op:'join',code,nick:'QA'+(i+1)})
    await peer.wait('room')
    party.push(peer)
  }
  for (const peer of party) {
    peer.send('select',{id:'naruto'})
    if (peer !== host) peer.send('ready')
  }
  await host.wait('room',r=>r.slots.length===5 && r.slots.every((s,i)=>s.character && (!i || s.is_ready)))
  host.send('start')
  for (const [i,peer] of party.entries()) {
    const f = await peer.wait('13')
    assert.equal(f.kind,'palm')
    submit(peer, f, [i!==4])
  }
  for (const peer of party) {
    const result = await peer.wait('17')
    assert.deepEqual(result.winners,[4])
    const f = await peer.wait('10', f=>f.kind!=='')
    assert.equal(f.kind,'action')
    assert.equal(f.winner_id,4)
    if (peer===party[4]) {
      assert.ok(f.skills.length)
      submit(peer, f, [1,-1,-1,0])
    }
  }
  for (const peer of party) {
    const f = await peer.wait('10',f=>f.round===2)
    assert.equal(f.kind,'palm')
    assert.equal(f.players[4].energy,1)
  }
  console.log('5-seat shared room, single winner, charge and next round OK')
  for(const p of party)p.close()
  await terminalRejoin()
  await skillRules()
} finally {
  for (const s of peers) s.close()
}
