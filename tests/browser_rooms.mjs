// node tests/browser_rooms.mjs [ws://127.0.0.1:17779]
import assert from 'node:assert/strict'
const url = process.argv[2] || 'ws://127.0.0.1:17779'
const peers = []
async function connect(first) {
  const socket = new WebSocket(url)
  peers.push(socket)
  const send = (op, body = {}) => socket.send(JSON.stringify({op, ...body}))
  const queue = []
  const it = {send, wait: async (type, test = () => true) => {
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
try {
  const solo = await connect({op:'solo', mode:'classic', id:'naruto', count:1})
  const first = await solo.wait('10', f=>f.kind === 'gesture')
  assert.equal(first.players.length, 2)
  submit(solo,first,[1])
  await solo.wait('11')
  const tower = await connect({op:'solo',mode:'tower',id:'minato',allies:['sasuke']})
  const key = (await tower.wait('start')).save
  assert.equal((await tower.wait('62')).floor, 1)
  const reloaded = await connect({op:'solo',mode:'tower',save:key,resume:true})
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
} finally {
  for (const s of peers) s.close()
}
