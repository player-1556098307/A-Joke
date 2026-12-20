// Run the real page event handlers in two tabs with shared localStorage.
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import vm from 'node:vm'

const source = readFileSync(new URL('../browser/game.js', import.meta.url), 'utf8')
const localStorage = {getItem() {return null}}
function tab(id) {
  const el = {style:{setProperty(){}}, addEventListener(){}, replaceChildren(){}}
  const context = vm.createContext({localStorage, sessionStorage:{}, Audio:class {},
    document:{querySelector:()=>el}, innerWidth:960, innerHeight:540,
    setInterval(){}, clearTimeout(){}, addEventListener(){}})
  vm.runInContext(source + '\ntrack=sound=()=>{}',context)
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
