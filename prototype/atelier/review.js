'use strict'
;(()=>{
const {s,ui,cfg,catalog,icon,e}=K
if(ui.raw)return
const bar=document.querySelector('#bar'),dock=document.querySelector('#dock'),dialog=document.querySelector('#drawer')
const groups={U:'公共控件',M:'菜单与设置',C:'角色选择',B:'共用战场',A:'手势与出招',D:'特殊选择',R:'观战与结算',N:'联机对战',T:'慈悲尖塔',X:'异常与恢复'}
const directions={b:'票券套印',a:'人物海报'}
const routes=['R04','N01','N04','T01','T06','T08','T14','D14']
const quick={M02:'主菜单',C01:'经典对战',N01:'联机对战',T01:'慈悲尖塔'}
const code=(act,label,cls='',title='',disabled=false)=>`<button data-ui="${act}" class="${cls}" title="${e(title)}" ${title?'aria-label="'+e(title)+'"':''} ${disabled?'disabled':''}>${label}</button>`
const tick=(on)=>on?' on':''
const micro=(id,word,act=word)=>code('jump:'+id,word,'rv-jump'+tick(s.id===id),id+' '+act)
function render(){
 const both=cfg.shared.includes(s.id)
 const single=!both||!ui.compare,chosen=both?ui.variant:cfg.main
 const name=catalog[s.id][3]
 const inkScreen=!both&&/^[ABD]\d\d$/.test(s.id)
 const sealTitle={base:'07 原版',a:'脚下回锋',b:'独立纹章',c:'主次分层'}
 const inkSwitch=['base',...SealResults.choices].map(key=>code('seal:'+key,sealTitle[key],tick(K.sealChoice()===key),'对照'+sealTitle[key])).join('')
 bar.innerHTML=`<div class="rv-left">${code('jump:M02','<img src="../../assets/sky/menu/ajoke.svg" alt="AJOKE">','rv-brand','从主菜单开始')}${code('catalog',icon('grid',16)+'目录 <small>95</small>','rv-menu','界面目录，按编号搜索')}${s.id==='B04'?code('inkbook','图鉴与对照','rv-ink','查看全部 31 枚图标与战场原尺寸对照'):code('jump:B04','墨锋 Buff','rv-ink','查看墨锋状态栏')}</div>
 <div class="rv-versions">${inkScreen?inkSwitch:[cfg.main,cfg.alt].map((v,i)=>code('variant:'+v,directions[v]+(!i?'<em>推荐</em>':''),tick(single&&chosen===v),both?'保持状态切换到'+directions[v]:i?'此页仅有推荐案':'当前页面沿用推荐案',!both&&i===1)).join('')}${inkScreen?'':code('dual',icon('compare',17)+'并排',tick(!single),both?'同状态并排比较':'仅在共有的八个场景提供对比',!both)}</div>
 <div class="rv-right">${code('test',icon('adjust',18)+'<span>画幅</span>','rv-tool','画幅、安全区与动效')}${code('info',icon('book',18)+'<span>评审</span>','rv-tool','查阅设计说明与评审记录')}${code('play',icon('expand',17),'rv-tool','隐藏审稿工具，Esc 返回')}</div>`

 dock.innerHTML=`<div class="rv-footer"><div class="rv-here">${code('previous',icon('back',17),'rv-step','上一个条目')}${code('catalog',`<span>${s.id}</span>${name}`,'rv-name','浏览界面清单')}${code('next',icon('arrow',17),'rv-step','下一个条目')}</div>
 <div class="rv-route">${Object.entries(quick).map(([id,label])=>micro(id,label)).join('')}</div>
 <div class="rv-opts">${code('reset',icon('refresh',16),'rv-step','重置当前样例')}${code('samples',icon('dice',17)+'场景切换','rv-primary','切换分支或进入决胜回合')}</div></div>
 <div class="rv-meta"><span>本地交互原型 · 模拟对局</span><span>${both?single?'可切换两案 · 保留当前操作':'①　'+directions[cfg.main]+'　　 /　　 ②　'+directions[cfg.alt]:inkScreen?sealTitle[K.sealChoice()]+' · 点击状态查看详情':'仅推荐案'}${ui.safe?'　 ·　安全区开启':''}</span></div>`
 document.title='AJOKE · '+s.id+' '+name
 if(ui.compare&&both){
    document.querySelectorAll('.frame').forEach((node,i)=>node.dataset.label=directions[i?cfg.alt:cfg.main])
 }
}
function pop(title,html,cls=''){
 dialog.className=cls
 dialog.innerHTML=`<header><h2>${title}</h2>${code('dismiss',icon('close',21),'rv-step','关闭')}</header><div class="rv-content">${html}</div>`
 if(!dialog.open)dialog.showModal()
}
const blocks=(obj,group)=>`<section><h3>${group}</h3><div class="rv-actions">${Object.entries(obj).map(([key,word])=>code(key,word)).join('')}</div></section>`
function samples(){
 const id=s.id,g=id[0]
 let html=''
 if(g==='R'||id==='R04')html+=blocks({'res:win':'获胜','res:lose':'落败','res:draw':'平局','res:team':'甲队获胜','res:early':'提前结算','res:empty':'无记录','jump:R01':'离场观战','jump:R08':'网页摘要'},'结算与观战')
 if(g==='N')html+=blocks({'jump:N01':'公开列表','case:noRoom':'无匹配房间','case:badCode':'加入失败','jump:N04':'房主视角','jump:N05':'八人满席','jump:N06':'成员视角','case:two':'2 对 2','jump:N07':'管理 AI','jump:N08':'房间时限','jump:N09':'聊天','jump:X02':'连接失败'},'房间')
 if(g==='T')html+=blocks({'jump:T01':'本地队伍','case:solo':'单人无存档','jump:T03':'合作房','case:coopMember':'合作成员','jump:T05':'读档覆盖','jump:T06':'首次对话','case:dead':'再次进塔','case:annoyed':'第 5 次','case:eerie':'第 9 次','case:exception':'第 10 次','case:floor1':'首层战斗','jump:T08':'精英层','case:boss':'首领一阶段','jump:T10':'首领转阶段','jump:T12':'选择祝福','jump:T13':'等待队友','case:fail':'挑战失败','jump:T14':'征服尖塔'},'尖塔分支')
 if('ABDR'.includes(g)||id==='T08')html+=blocks({'fight:final':'决胜回合','fight:exit':'即将离场','fight:draw':'同归于尽','fight:tie':'平局重出','fight:palmSingle':'一人晋级','fight:palmTie':'手心手背平局','fight:overtime':'加赛等待','fight:gate':'八门 · 生命代付','fight:used':'限定已用','fight:down':'击飞限制','fight:control':'联机接管','fight:reportEmpty':'空战报','fight:counter':'迎击无闪避','fight:empty':'无可投影','fight:stack':'日影舞已选两段','case:timeout':'模拟超时'},'战斗样例')
 if(g==='X')html+=blocks({'jump:X01':'资源与横放','jump:X02':'连接中断','jump:X03':'重同步','jump:X04':'无法恢复','jump:X05':'恢复网页对局','jump:X06':'存档异常','jump:X07':'轻提示'},'中断与恢复')
 if(g==='M'||g==='C'||g==='U')html+=blocks({'jump:M08':'封面主题','jump:M05':'难度与显示','jump:M07':'网页版设置','jump:C04':'查看立绘','jump:C05':'四人演练'},'启动与选人')
 html+=blocks({'jump:B04':'墨锋状态栏','inkbook':'图鉴与完整对照'},'墨锋 · Buff')
 html+=blocks({'size:2':'两人','size:4':'四人','size:5':'五人','size:8':'八人','jump:A07':'技能行动','jump:D14':'圣剑锻造','jump:R04':'对战结算'},'开局与关键决策')
 html+=blocks(Object.fromEntries(routes.map(k=>['jump:'+k,k+'　'+catalog[k][3]])),'两案对比')
 if(g==='N')html+=blocks({'case:peerLost':'成员重连中','case:noService':'服务未连接','case:webLobby':'网页建房'},'房间边界')
 if(g==='T')html+=blocks({'story:low':'危血','story:down':'队员阵亡','story:lost':'精英离场','story:clear':'通关对白','case:webTower':'网页组队','case:rewardSync':'重连补领','case:rewardTime':'祝福超时'},'剧情与合作')
 if(g==='R')html+=blocks({'case:reviewEmpty':'空回放','case:noSkills':'空技能记录','case:webTowerResult':'网页尖塔战报','case:cheer':'联机观战'},'其他战报')
 if(g==='X')html+=blocks({'case:rotate':'横放提醒','case:expired':'会话过期','case:conflict':'其他页面接管','case:rewardSync':'同步待领祝福'},'恢复分支')
 if(g==='M'||g==='C')html+=blocks({'case:webMenu':'网页主菜单','case:webLobby':'网页联机','case:webTower':'网页尖塔'},'独立网页')
 if(['B01','A01','A02','A07','A09','D09','D10','T12','T13'].includes(id))html+=blocks({'disconnect':'模拟断线并恢复当前选择'},'中断恢复')
 if(g==='D'||g==='A')html+=blocks({'fight:forgeFree':'锻造 · 无需目标'},'额外决策')
 pop('场景切换',html)
}
function change(key){
 let id=s.id,fields={}
 switch(key){
 case 'timeout':K.action('timeout');return
 case 'peerLost':id='N05';break
 case 'noService':id='N01';fields={netOffline:true};break
 case 'reviewEmpty':id='R06';fields={result:'empty'};break
 case 'noSkills':id='R07';fields={result:'empty'};break
 case 'webMenu':id='M02';fields={web:true};break
 case 'webLobby':id='N01';fields={web:true};break
 case 'webTower':if(K.webTower){K.reset('T01');K.webTower(s);K.draw();return}id='T01';fields={web:true};break
 case 'webTowerResult':id='R08';fields={web:true,webTower:true};break
 case 'cheer':id='R01';fields={mode:'net'};break
 case 'rewardTime':if(!['T12','T13'].includes(s.id))K.reset('T12');s.coop=true;K.action('timeout');return
 case 'rotate':id='X01';fields={netStep:'rotate'};break
 case 'expired':id='X04';fields={expired:true};break
 case 'conflict':id='X06';fields={conflict:true,web:true};break
 case 'rewardSync':id='X03';fields={mode:'tower',floor:4,coop:true,rewardResume:true};break
 case 'two':id='N04';fields={kind:'2v2',limit:4};break
 case 'badCode':id='N01';fields={code:'999999'};break
 case 'noRoom':id='N01';fields={query:'未开房'};break
 case 'dead':case 'annoyed':case 'eerie':case 'exception':id='T06';fields={death:true,floor:8,deaths:({dead:2,annoyed:5,eerie:9,exception:10})[key]};break
 case 'coopMember':id='T03';fields={host:false};break
 case 'solo':id='T01';fields={saved:0};break
 case 'fail':id='T14';fields={won:false,floor:12};break
 case 'floor1':id='T08';fields={floor:1,gifts:[]};break
 case 'boss':id='T08';fields={floor:16,boss2:false};break
 }
 K.reset(id)
 Object.assign(s,fields)
 if(key==='peerLost')Object.assign(s.members[1],{ready:false,disconnected:true})
 if(key==='solo')s.squad=[s.squad[0],null,null]
 if(key==='two')s.members=s.members.slice(0,4)
 if(key==='coopMember'){s.squad[0].host=false;s.squad[1].host=true}
 if(id==='T08')K.go('T08')
 K.draw()
 if(key==='badCode')K.action('join')
}
function settings(){
 const item=(name,act,on)=>code(act,icon(on?'check':'minus',15)+name,tick(on))
 pop('预览设置',`<section><h3>画面比例</h3><div class="rv-actions">${[['auto','跟随窗口'],['1.77777778','16∶9'],['2.22222222','20∶9'],['1.33333333','4∶3']].map(([k,t])=>code('ratio:'+k,t,tick(ui.ratio===k))).join('')}</div></section>
 <section><h3>体验检查</h3><div class="rv-actions">${item('安全区','safe',ui.safe)}${item('简化特效','reduce',s.reduced)}${item('运行倒计时','clock',ui.clock)}${item('浏览器全屏','full',document.fullscreenElement)}</div></section>
 <p>按方向键移动，回车确认，Esc 返回。触屏可拖动名册。审稿默认冻结时钟，便于逐帧查看。开启后仅战斗选择计时。</p><p>原型保留 960 × 540 的内容区，超宽和 4∶3 由两侧或上下方的背景补足。安全区会预留左右各 36 像素、上下各 18 像素。</p>`)
}
function info(){
 const meta=catalog[s.id]
 pop('审稿说明',`<section><h3>${meta[0]}　${meta[3]} · ${meta[8]}</h3><p>${e(meta[4])}</p><p>${e(meta[5])}</p><p>检查要点　${e(meta[6])}</p></section>
 <section><h3>两种方向</h3><p>票券套印强调按行比较和明确的操作入口。人物海报突出赢家、对峙和角色交接。两案共用同一数据，七个主页面与圣剑锻造可切换或并排。</p><p>先从主菜单进入三条路线，或在场景切换中直达决胜回合。对局、房间、存档和网络反馈使用本地样例，不连接正式服务。</p></section>
 <div class="rv-links"><a href="report.html" target="_blank">完整评审与覆盖表 ↗</a><a href="guide.html" target="_blank">风格参考板 ↗</a></div>`)
}
function catalogue(){
 pop('界面目录',`<label class="rv-filter">${icon('search',18)}<input id="rv-search" autocomplete="off" placeholder="输入编号或名称，如 D14、联机、祝福"></label><div class="rv-bins"></div>`,'rv-wide')
 const input=dialog.querySelector('input')
 const result=dialog.querySelector('.rv-bins')
 function update(){
   const q=input.value.trim().toLowerCase()
   result.innerHTML=Object.entries(groups).map(([g,n])=>{
    const rows=CATALOG.filter(r=>r[0][0]===g&&(r.slice(0,4).join(' ')).toLowerCase().includes(q))
    if(!rows.length)return ''
    return `<section><h3>${g}　${n}</h3><div>${rows.map(([id,,,name])=>code('jump:'+id,`<small>${id}</small>${name}${cfg.shared.includes(id)?icon('compare',15):''}`,tick(s.id===id))).join('')}</div></section>`
   }).join('')||'<p>没有匹配的条目，换一个名称或编号试试。</p>'
 }
 input.oninput=update
 input.onkeydown=ev=>{if(ev.key==='Enter')result.querySelector('button')?.click()}
 update();input.focus()
}
function command(act){
 const [key,v]=act.split(':')
 if(dialog.open)dialog.close()
 switch(key){
 case 'catalog':catalogue();return
 case 'seal':
   if(v==='base'||SealResults.choices.includes(v))K.sealView=v
   break
 case 'inkbook':{
   const lab='../hud-lab/seals/index.html?design='+K.sealChoice()+'&page=collection'
   pop('墨锋 · 状态栏',`<iframe title="墨锋战场、状态图鉴与盲评" src="${lab}"></iframe>`,'rv-sealbook')
   return
 }
 case 'test':settings();return
 case 'samples':samples();return
 case 'info':info();return
 case 'dismiss':return
 case 'disconnect':K.breakConnection();return
 case 'jump':K.direct(v);return
 case 'reset':K.direct(s.id);return
 case 'previous':case 'next':{
   const list=routes.includes(s.id)?routes:CATALOG.map(r=>r[0])
   K.direct(list[(list.indexOf(s.id)+(key==='next'?1:-1)+list.length)%list.length]);return}
 case 'variant':ui.compare=false;ui.variant=v;break
 case 'dual':ui.compare=!ui.compare;break
 case 'res':K.reset('R04');s.result=v;break
 case 'case':change(v);return
 case 'story':if(K.storySample)K.storySample(v);return
 case 'size':K.reset('C01');s.count=Number(v);K.action('startClassic');return
 case 'fight':if(K.fightSample)K.fightSample(v);return
 case 'ratio':ui.ratio=v;break
 case 'safe':ui.safe=!ui.safe;break
 case 'reduce':s.reduced=!s.reduced;break
 case 'clock':ui.clock=!ui.clock;break
 case 'full':K.action('fullscreen');return
 case 'play':ui.play=!ui.play;document.body.classList.toggle('rv-hide',ui.play);break
 }
 K.draw()
}
document.addEventListener('click',ev=>{
 let item=ev.target.closest('[data-ui]')
 if(item&&!item.disabled)command(item.dataset.ui)
 if(ev.target===dialog){const r=dialog.getBoundingClientRect();if(ev.clientX<r.left||ev.clientX>r.right||ev.clientY<r.top||ev.clientY>r.bottom)dialog.close()}
})
window.review={command,render}
render();K.fit()
})()
