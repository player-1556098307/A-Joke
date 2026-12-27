'use strict'
;(()=>{
const {src,icon,e}=K
const b=(key,body,cls='',label='')=>`<button data-do="${key}" class="${cls}" ${label?'aria-label="'+e(label)+'"':''}>${body}</button>`
const modeLabels=['经典对战','联机对战','慈悲尖塔']
const subs=['1–7 名 AI 对手','自由混战  /  2 对 2','单人或组队闯关']
const cats=['声音','对战与显示','联机房间','封面主题']
const tabs=['M04','M05','M06','M08']
const exhibit={U01:'M02',U02:'M02',U03:'M06',U04:'C01',U05:'C04',U06:'M09',U07:'M01'}
const themes=['鲸游云海','悬浮深海','蚀日尖塔','逆向阶梯']
const glyph=(index,size=20)=>`<span aria-hidden="true" class="mn-glyph" style="width:${size}px;height:${size}px;background-position:${-size*index}px 0"></span>`
const seal=(index,d=55)=>`<span class="mn-seal" style="width:${d}px;height:${d}px;background-position:${-d*168/144*index}px center"></span>`
function front(s){
 return `<div class="mn-stage" style="background-image:url(art/sky${s.theme}.webp)">
   <img class="mn-left" src="${src}menu/cast/naruto.png" alt="">
   <img class="mn-right" src="${src}menu/cast/sasuke.png" alt="">
   <img class="mn-logo" src="${src}menu/ajoke.svg" alt="AJOKE">
 </div>`
}
function webMenu(s){
 return `<div class="mn-web-home"><div class="mn-system">${b('fullscreen',icon('expand')+'全屏')+b('M07',icon('cog')+'设置')}</div>
 <nav><img src="${src}interface/celestial_title.png" alt="猜拳对战"><small>Ａ　ＪＯＫＥ</small>${['C01','N01','T01'].map((k,i)=>b(k,seal(i,42)+`<span>${modeLabels[i]}<small>${subs[i]}</small></span>${icon('next',18)}`)).join('')}</nav>
 </div>`
}
K.menu=menu
const back=()=>b('M02',icon('back',19)+'返回','mn-back')
function menu(s){
 if(s.web)return webMenu(s)
 return `<div class="mn-menu">${front(s)}<div class="mn-rail">${['C01','N01','T01'].map((id,i)=>b(id,`<span>${seal(i)}<span>${modeLabels[i]}<small>${subs[i]}</small></span><i>${icon('play',13)}</i></span>`,'mn-ticket')).join('')}</div>
 <div class="mn-system">${b(s.web?'M07':'M03',icon('cog')+'设置')}${s.web?b('fullscreen',icon('expand')+'全屏'):b('M09',icon('power')+'退出')}</div></div>`
}
const row=(text,content,symbol)=>`<div class="mn-row"><span>${symbol!=null?glyph(symbol,19):''}${text}</span><div>${content}</div></div>`
const toggle=(key,on)=>b('setToggle:'+key,`<i></i>${on?'开启':'关闭'}`,'mn-toggle '+(on?'on':''))
const option=(key,val,items)=>items.map(t=>b('opt:'+key+':'+t,t,'mn-choice '+(val===t?'chosen':''))).join('')
function metric(key,v){
 if(key==='clock')return v? v+' 秒':'不限时'
 if(key==='animation')return v+'×'
 return key.startsWith('t')?v+' 秒':v+'%'
}
function slider(label,key,value,min,max,step,idx){
 const pct=100*(value-min)/(max-min)
 return row(label,`<input aria-label="${label}" type="range" data-adjust="${key}" min="${min}" max="${max}" step="${step}" value="${value}" style="--fill:${pct}%"><output>${metric(key,value)}</output>`,idx)
}
const volumes=s=>['音乐','音效','环境','语音'].map((name,i)=>slider(name,'v'+i,s.volumes[i],0,100,1,i+4)).join('')
const difficulty=s=>row('人机难度',option('difficulty',s.difficulty,['普通','末日']))
function sheet(s,tab){
 switch(tab){
 case 1:return slider('单机倒计时','clock',s.clock,0,180,1)+slider('演出速度','animation',s.animation,.5,2.5,.25)+difficulty(s)+row('AI 速度',option('aiSpeed',s.aiSpeed,['慢','中','快']))+row('简化特效',toggle('reduced',s.reduced))+row('全屏显示',toggle('fullScreen',!!document.fullscreenElement))
 case 2:return row('服务器地址',`<input data-field="server" maxlength="128" placeholder="默认服务器" value="${e(s.server)}">`)+s.times.map((t,i)=>slider(K.timeLabels[i],'t'+i,t,3,120,1)).join('')
 case 3:return `<div class="mn-preview">${front(s)}</div><div class="mn-themes">${themes.map((t,i)=>b('theme:'+i,`<img src="art/sky${i}.webp" alt=""><span>${t} ${s.theme===i?icon('check',16):''}</span>`,i===s.theme?'chosen':'')).join('')}</div>`
 default:return row('游戏音效',toggle('sfx',s.sfx))+volumes(s)+row('试听',['确认','聚气','护盾','语音'].map((t,i)=>b('audition:'+i,glyph(10,14)+t,'mn-choice')).join(''))
 }
}
function settings(s,id){
 const tab=Math.max(0,tabs.indexOf(id))
 return `<div class="mn-settings" style="background-image:linear-gradient(90deg,#0a2434bc,#07172595),url(art/sky${s.theme}.webp)">
  <div class="mn-side">${back()}<h1>系统设置</h1>${cats.map((c,i)=>b(tabs[i],glyph(i,21)+c,'mn-cat '+(tab===i?'chosen':''))).join('')}</div>
  <section class="mn-sheet"><div class="mn-head"><h2>${cats[tab]}</h2>${b('defaults:'+tab,glyph(9,18)+'恢复本页默认值')}</div><div class="mn-form mn-form-${tab}">${sheet(s,tab)}</div></section></div>`
}
function webSettings(s){
 return `<div class="k-overlay"><section class="mn-sheet mn-web" role="dialog" aria-modal="true">
 <div class="mn-head"><h2>设置</h2>${b('webDone',icon('close'),'','关闭设置')}</div>
 <div class="mn-form">${volumes(s)}${row('演出速度',option('animation',s.animation,[1,1.5,2]))}${difficulty(s)}</div>
 <p>数字键 1、2 选手心或手背，1、2、3 选石头、剪刀或布。空格聚气。点角色查看技能与状态。</p>
 <div class="k-ops">${K.btn('fullscreen','切换全屏')+K.btn('webDone','完成','prime')}</div></section></div>`
}
function start(s){
 let id=s.id
 if(exhibit[id])id=exhibit[id]
 if(id==='C01'||id==='C04')return K.selection(s)
 if(id==='M01')return `<button class="mn-boot" data-do="M02" aria-label="进入主菜单"><img src="${src}menu/boot.png" alt="AJOKE"></button>`
 if(id==='M02')return menu(s)
 if(id==='M09'||id==='M07')return `<div inert>${menu(s)}</div>`+(id==='M07'?webSettings(s):K.modal('退出游戏','确定要退出游戏吗？',K.btn('M02','取消')+K.btn('quitGame','退出游戏','prime')))
 if(id[0]==='M')return settings(s,id)
}
let current
function sound(s,i){
 current?.pause()
 let volume=s.volumes[i===3?3:1]/100
 if((!s.sfx&&i!==3)||!volume){K.toast(i===3?'语音静音':'音效静音');return}
 current=new Audio('../../assets/audio/'+(i===3?'voice/big_herta_intro.ogg':'sfx/'+['ui_click','charge','shield'][i]+'.wav'))
 current.volume=volume
 current.play().catch(()=>K.toast('当前无法试听'))
}
function fullscreen(){
 const op=document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen()
 op.catch(()=>K.toast('浏览器未允许全屏'))
}
function handle(s,key,val,more){
 switch(key){
 case 'defaults':
   if(val==='0'){s.volumes=[60,75,44,45];s.sfx=true}
   if(val==='1'){Object.assign(s,{clock:60,animation:1,difficulty:'普通',aiSpeed:'快',reduced:false});if(document.fullscreenElement)fullscreen()}
   if(val==='2'){s.server='';s.times=[...K.times]}
   if(val==='3')s.theme=0
   break
 case 'opt':s[val]=val==='animation'?Number(more[0]):more[0];break
 case 'setToggle':if(val==='fullScreen')fullscreen();else s[val]=!s[val];break
 case 'fullscreen':fullscreen();break
 case 'webDone':if(s.modal==='webSettings')s.modal='';else K.go('M02');break
 case 'theme':s.theme=Number(val);break
 case 'audition':sound(s,Number(val));return true
 case 'quitGame':K.go('M02');requestAnimationFrame(()=>K.toast('退出操作已模拟，返回审稿入口'));break
 default:return
 }
 return true
}
function init(s,id){
 if(id==='U05')s.full=true
 if(['M07','X05','R08'].includes(id))s.web=true
}
function enter(s,id){
 if(id==='M02'){s.full=false;s.practice=false;s.preview='';s.mode='classic'}
}
function after(s){
 if((s.id==='M01'||s.id==='U07')&&s.bootId!==s.id){
  s.bootId=s.id;K.later(()=>K.go('M02'),s.reduced?1:1250)
 }else if(s.id!=='M01'&&s.id!=='U07')s.bootId=''
}
modules.push({init,enter,view:start,handle,after,modal:s=>s.modal==='webSettings'?webSettings(s):'',back(s){
 if(s.id[0]==='U'||s.id==='M01'){K.go('M02');return true}
}})
document.addEventListener('input',ev=>{
 const el=ev.target,key=el.dataset.adjust
 if(!key)return
 const value=Number(el.value),s=K.s
 if(key.startsWith('t'))s.times[Number(key[1])]=value
 else if(key.startsWith('v'))s.volumes[Number(key[1])]=value
 else s[key]=value
 el.style.setProperty('--fill',100*(value-Number(el.min))/(Number(el.max)-Number(el.min))+'%')
 el.nextElementSibling.textContent=metric(key,value)
})
document.addEventListener('fullscreenchange',()=>K.draw())
})()
