// Run the real page event handlers in two tabs with shared localStorage.
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import vm from 'node:vm'

const scripts = ['record.js','return_order.js','return_ink.js','ink_health.js','game.js'].map(file=>readFileSync(new URL('../browser/'+file, import.meta.url), 'utf8'))
const localStorage = {getItem() {return null}}
function tab(id) {
  const el = {style:{setProperty(){}}, addEventListener(){}, replaceChildren(){}}
  const context = vm.createContext({localStorage, sessionStorage:{}, Audio:class {},
    document:{querySelector:()=>el,documentElement:{clientWidth:960,clientHeight:540},head:{insertAdjacentHTML(){}},addEventListener(){}},
    setInterval(){}, clearTimeout(){}, addEventListener(){}})
  vm.runInContext('window=globalThis',context)
  for(const script of scripts)vm.runInContext(script,context)
  vm.runInContext('track=sound=()=>{}',context)
  const receive = event => vm.runInContext('receive('+JSON.stringify(event)+')',context)
  receive(['start',{seat:0,mode:'tower',save:'shared',save_owner:id}])
  return (save_error='') => receive(['65',{victory:false,floor:1,stats:{},save_error}])
}
const oldDefeat = tab('first')
const currentDefeat = tab('second')
oldDefeat()
assert.equal(localStorage.towerKey,'shared')
oldDefeat('迟到的失败回包')
assert.equal(localStorage.towerOwner,'second')
currentDefeat('结算未落盘')
assert.equal(localStorage.towerKey,'shared')
assert.equal(localStorage.towerOwner,'second')
currentDefeat()
assert.equal(localStorage.towerKey,undefined)
console.log('Browser checkpoint key ownership OK')
