'use strict'
;(()=>{
const $=id=>document.getElementById(id)
const primary='review/final-screen/'
const groups={U:'公共控件',M:'主菜单与设置',C:'角色选择',B:'战场与信息',A:'手势与行动',D:'角色决策',R:'观战与结算',N:'联机大厅与房间',T:'慈悲尖塔',X:'异常与恢复'}
const copies={
 R04:'沿用选人时的人物圆窗、主菜单的票根主操作。把回合与加赛收在战绩栏，已离场的人仍能查看个人表现。',
 N01:'沿用联机电话章和模式票，名册里的斜切旗改作大厅标题。用文字和底色共同区分可加入、已满、对战中。',
 N04:'保留选人名册和四景透窗。将经典模式的 AI 人数条换成席位、身份与准备状态，房主和成员分别提供可用操作。',
 T01:'复用选人主图和技能栏，沿用房间的换位逻辑。三人分列，单独显示继续挑战，防止把新开误认为续关。',
 T06:'延续斜切名签和票根收口。使用神官的光环与圣典中轴引导阅读，分开舞台说明、说话内容与继续按钮。',
 T08:'沿用 B01 顶栏、脚点和右下手势区。增加尖拱守层者、楼层进度与祝福入口，保持视线从阶段落向场内目标。',
 T14:'以神官的金色圆弧接续塔门，用结算表的数字对齐组织队伍数据。精英、首领另设图例，失败的止步层与已通过层分开。',
 D14:'沿用战斗阶段带和右下选择区。将施法关系分成决策者、施放者与受击者，同名角色显示席号。右上可以打开技能全文。'
}
const kin={
 U:'沿用主菜单稳定的点击范围和设置的选中标记。通过现有页面演示同一组件在不同输入方式下的反应。',
 M:'沿用主菜单的深墨底和暖纸票面。朱红用于选中或确认，密集选项落在同一张票上。',
 C:'保留圆窗环境和斜切姓名。等级、选中和操作焦点采用不同标识，展开立绘时让出人物轮廓。',
 B:'沿用庭院的蓝金顶栏和贴近角色的名牌。将临时信息移到边沿，保留主要决策所需的场景。',
 A:'沿用战场阶段倒计时和动作票。只展现当前输入，已选择、待揭晓和不能使用分别说明。',
 D:'沿用战场顶栏与本人形象。二选一、多人候选、分步决策、逐段分配各自有独立的动作与退回规则。',
 R:'从庭院名牌和结果票根取色。按人、按回合和按技能保留不同阅读顺序，结束后有清晰去向。',
 N:'沿用模式徽章和选人色签。房间码与昵称可区分，成员权限和房主权限有不同反馈。',
 T:'延续神官金线和塔内紫色纵深。剧情、奖励和结算保持不同的阅读重心，等待时显示当前领取人。',
 X:'沿用触发页的底景和设置的票纸。只有阻断式确认拦截背景，轻提示保留原来的操作区。'
}
const changes={
 M05:'对战与显示新增普通和末日两档人机难度。',M07:'采用网页现有音量、难度和快捷键选项，完成后回到原入口。',B03:'跟随既有脚点，重名目标用席号区分。',B04:'血槽按上限等分，状态贴近持有者，按图标读取说明。',D02:'累计聚气 4 点解锁，发动时不扣气。',T11:'打开时保留当前瞄准和回合，已消耗的祝福单独列出。',T12:'三张整卡说明受益人、效果、稀有度和唯一性。全员出现后才开放点选。',X06:'存档失败提示改到行动区，不盖住台上名牌。'
}
const reviewer=APPROVAL.passed?'复评通过':'复评中'
const ids=Object.keys(copies)
const html=t=>String(t).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
function plate(id){
 const row=CATALOG.find(r=>r[0]===id)
 document.querySelectorAll('.pair-nav button').forEach(el=>el.classList.toggle('on',el.dataset.id===id))
 $('plates').innerHTML=['b','a'].map((v,i)=>`<figure><a href="index.html?v=${v}#${id}"><img alt="${row[3]} · ${i?'人物海报':'票券套印'}" src="${primary}${i?'alt-':''}${id}.jpg"></a><figcaption>${i?'02　人物海报':'01　票券套印'}　<a href="index.html?v=${v}#${id}">打开此案 ↗</a></figcaption></figure>`).join('')
 $('design').textContent=copies[id]
}
document.querySelector('.pair-nav').innerHTML=ids.map(id=>`<button data-id="${id}">${id}　${CATALOG.find(r=>r[0]===id)[3]}</button>`).join('')
document.querySelector('.pair-nav').onclick=ev=>{if(ev.target.dataset.id)plate(ev.target.dataset.id)}
plate('R04')
$('verdict').innerHTML=APPROVAL.records.map(([title,text])=>`<article><b>${title}</b><div>${text}</div></article>`).join('')
$('checks').innerHTML=`<p>95 个主案入口与 8 个备选入口，分别检查 1280×720、960×540、1600×720、960×720 及模拟安全区，共 515 组。首屏检查可见控件中心、越界和资源加载，再对名单中未露出的项目进行滚动测试。</p>
<p>19 名角色共 80 条技能。三条路线均经浏览器实点。经典另跑过 14 回合双人示例并核对统计与回放。尖塔连测采用每层决胜回合样例，核对 15 次本人选奖和 30 次 AI 选奖。<a href="review/retested/checks.json">五人同角色锻造复验 ↗</a></p>`
$('group').innerHTML+=Object.entries(groups).map(([g,t])=>`<option value="${g}">${g}　${t}</option>`).join('')
$('kind').innerHTML+=[...new Set(CATALOG.map(r=>r[8]))].map(k=>`<option>${k}</option>`).join('')
const owners={主代理:'主代理 · 共用组件与审稿',战斗:'战斗设计组',结算:'结算与联机组',联机:'结算与联机组',尖塔:'尖塔设计组'}
function details(r){
 const [id,shape,context,name,desc,control,conditions,locations,group,lead]=r
 const what=copies[id]||changes[id]||kin[id[0]]
 const owner=copies[id]?'套印与海报两组 · '+owners[lead]:owners[lead]
 const links=[...new Set(locations.split(' ').map(f=>f.split(':')[0]))].map(f=>`<a target="_blank" href="../../${f}">${f.split('/').at(-1)}</a>`).join('　')
 return `<details><summary><small>${id}</small><span>${name}</span><span>${context}</span><span>${group}</span><em>${reviewer} ＋</em></summary>
  <div><div><p><b>${shape}</b>${html(desc)}</p><p><b>交互</b>${html(control)}</p><p><b>核对</b>${html(conditions)}</p>
  <p><b>设计</b>${what}</p><p><b>分工</b>${owner}</p><p><b>依据</b>${links}</p>
  <div class="links"><a href="index.html#${id}">打开原型</a>${copies[id]?`<a href="index.html?v=a#${id}">打开备选</a>`:''}</div></div>
  <aside><a href="${primary}${id}.jpg"><img alt="${name}原型" src="${primary}${id}.jpg" loading="lazy">原型整屏 ↗</a></aside></div></details>`
}
function filter(){
 const q=$('find').value.trim().toLowerCase()
 let rows=CATALOG.filter(r=>(!$('group').value||r[0].startsWith($('group').value))&&(!$('kind').value||$('kind').value===r[8])&&r.slice(0,7).join(' ').toLowerCase().includes(q))
 $('table').innerHTML=rows.map(details).join('')||'<p>没有匹配的界面，请调整关键词或分组。</p>'
 $('total').textContent=rows.length+' / '+CATALOG.length
}
for(const key of ['find','group','kind'])$(key).oninput=filter
filter()
})()
