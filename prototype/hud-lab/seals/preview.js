(() => {
  const $ = s=>document.querySelector(s)
  const {catalog,frames,sigils}=FieldProof
  const plans={base:'07 原版',a:'脚下回锋',b:'独立纹章',c:'主次分层'}
  const notes={
    base:'原 07 墨锋版本保留调整前的状态栏与显示顺序。',
    a:'横向血槽和数字按画幅绘制，状态排在角色脚下。点折页查看隐藏状态。',
    b:'用独立纹章和墨线归组，空隙露出战场。右下读数，右上翻页。',
    c:'控制和标记优先占据靠近人物的主印。其他状态从内向外排布。'
  }
  const scenes={day:'日间交锋',bare:'无状态',one:'单枚',three:'三枚',five:'五项以上',dense:'八人满载',critical:'危血控制',pair:'多人标记',shield:'双位护盾',aim:'瞄准详情',night:'夜间',tower:'尖塔',limit:'全状态'}
  const list=Object.keys(scenes)
  const rules=[...catalog.items,{...catalog.singleShield,field:'holy',tone:'gold',value:'once'}]
  const oldPaths=[...new DOMParser().parseFromString(sigils,'image/svg+xml').documentElement.children]
  const first=SealResults.choices[0] || 'base'
  const params=new URLSearchParams(location.search)
  const start=params.get('design')
  let page='battle', plan=SealResults.choices.includes(start)||start==='base'?start:first, last=plan==='base'?first:plan, scenario='day', resolution='1280x581'
  let atlas='new', selected='ftg_marked_by', native=false, focus=null, model, shotKey=''
  const stage=$('#mount'), clip=$('#window')
  const styles=document.createElement('style')
  styles.textContent=Object.values(SealDesigns).map(v=>v.css).join('\n')
  document.head.append(styles)

  function press(key,v) {
    for(const b of document.querySelectorAll('button[data-'+key+']'))b.setAttribute('aria-pressed',String(b.dataset[key]===String(v)))
  }
  function sprite(rule,old) {
    return old ? `<svg viewBox="0 0 24 24" aria-hidden="true">${oldPaths[rule.icon].innerHTML}</svg>` : SealArt[rule.field]
  }
  function status(raw,index,users,old) {
    const rule=rules.find(r=>r.icon===raw.icon)
    const v=raw.value
    const who=pid=>{
      const owner=users.find(p=>p.pid===pid)
      return owner?`${pid+1} 号 · ${owner.name}${owner.me?'（我）':''}`:'来源未知'
    }
    let units={turns:`剩 ${v} 回合`,count:`${v} 层`,shield:`${v} 点`,double:'下次 ×2',once:'抵挡 1 次',copy:v,glory:`${v} / 4`,phase:`第 ${v} 阶段`}[rule.value]||''
    let source=''
    if(rule.value==='owners') {
      units=v.length+' 名施术者'
      source='来自 '+v.map(who).join('、')
    } else if(rule.value==='delayed'){
      units=v.length+' 段'
      source=v.map(h=>h.damage+' 伤 · '+h.trigger_in+' 回合后 · '+who(h.attacker_id)).join('、')
    } else if(rule.value==='count'){
      units=v+' '+({clone_count:'个分身',bell_count:'口钟',gate_count:'门',phantom_count:'个幻影'}[rule.field]||'层')
    }
    return {...raw,index,units,source,label:rule.label,field:rule.field,effect:rule.effect,priority:SealRules.priority(rule.field),
      svg:sprite(rule,old),tone:catalog.colors[rule.tone]}
  }
  function imageSrc(key){
    return window.SealAssets?.[key] || 'frames/'+key+'.webp'
  }
  function oldButtons(u) {
    const sizes=u.items.slice(0,u.visible).map(b=>b.count?20+7*b.count.length:23)
    if(u.items.length>u.visible)sizes.push(14+7*String(u.items.length-u.visible).length)
    return `<div class="ribbon reference" style="width:${u.old[2]}px">${sizes.map((w,i)=>`<button data-i="${i===u.visible?'more':i}" style="flex-basis:${w}px"></button>`).join('')}</div>`
  }
  function renderRow(u) {
    if(!u.items.length)return ''
    if(plan==='a')return `<div class="rail sole" style="left:${u.x}px;top:${u.y}px" data-unit="${u.pid}">${SealDesigns.a.render(u)}</div>`
    const old=plan==='base'
    const [x,y,w]=u.old
    const edge=old?(u.side==='left'?x+w:x):u.x+(u.side==='left'?-u.gap:u.gap)
    return `<div class="rail ${u.side}" style="left:${edge}px;top:${old?y:u.y}px" data-unit="${u.pid}">${old?oldButtons(u):SealDesigns[plan].render(u)}</div>`
  }
  function fit() {
    if(!clip.clientWidth)return
    const [w,h]=resolution.split('x').map(Number)
    const span=native?w:Math.min(w,Math.max(clip.clientWidth,window.innerWidth<761?Math.min(w,960):0))
    $('#frame').style.cssText=`width:${span}px;height:${h*span/w}px`
    stage.style.transform=`scale(${span/w})`
    $('#native').textContent=native?'适应窗口':'按原尺寸查看'
  }
  function background(){
    const face=plan==='a'?'foot-'+shotKey+(focus&&scenario==='aim'&&window.innerWidth>=761?'-detail':''):shotKey
    if($('.ground').dataset.frame!==face){
      $('.ground').dataset.frame=face
      $('.ground').src=imageSrc(face)
    }
  }
  function draw(){
    const key=scenario+'-'+resolution
    const raw=frames[key]
    const [w,h]=resolution.split('x').map(Number)
    if(key!==shotKey){
      stage.style.cssText=`width:${w}px;height:${h}px`
      stage.innerHTML=`<img class="ground" alt="游戏战场"><img class="mask" alt=""><div class="layers"></div>`
      if(scenario!=='bare')$('.mask').src=imageSrc(key+'-ref')
      else $('.mask').removeAttribute('src')
      $('.layers').style.cssText=`width:${raw.w}px;height:${raw.h}px;transform:scale(${w/raw.w},${h/raw.h})`
      shotKey=key
    }
    background()
    if($('.mask'))$('.mask').hidden=plan!=='base'||scenario==='bare'
    model=raw.units.map(u=>{
      const view={...u,night:scenario==='night',items:u.items.map((o,i)=>status(o,i,raw.units,plan==='base'))}
      if(plan==='a'){
        const [x,y,visible]=FieldProof.feet[key].positions[u.pid]
        Object.assign(view,{x,y,visible,maxWidth:108})
      }
      if(plan==='a'||plan==='b')view.arranged=SealRules.arrange(view)
      return view
    })
    $('.layers').innerHTML=model.map(renderRow).join('')
    for(const b of stage.querySelectorAll('[data-i]')){
      const u=model.find(t=>t.pid===Number(b.closest('.rail').dataset.unit))
      const item=u.items[b.dataset.i]
      const name=item?item.label+' '+item.units:'另有 '+(u.items.length-u.visible)+' 项状态'
      b.setAttribute('aria-label',u.name+' · '+name)
    }
    press('design',plan);press('scene',scenario)
    $('#sceneTitle').textContent=scenes[scenario]
    $('#description').textContent=notes[plan]
    $('#compare span').textContent=plan==='base'?'返回脚下版':'对照 07 原版'
    $('#res').value=resolution
    fit()
    if(focus)showDetail()
  }
  function order(u) { return SealDesigns[plan]?.order?.(u) || u.arranged || u.items }
  function closeDetail(restore=false) {
    if(restore)stage.querySelector('.rail button[aria-pressed=true]')?.focus({preventScroll:true})
    focus=null
    background()
    $('#detail')?.remove()
    stage.querySelector('.rail button[aria-pressed=true]')?.removeAttribute('aria-pressed')
  }
  function showDetail(keepFocus=false) {
    const u=model.find(t=>t.pid===focus.pid)
    const status=u?.items[focus.index]
    if(!status)return closeDetail()
    const items=order(u)
    const idx=items.indexOf(status)
    const nav=items.map((s,i)=>`<button type="button" data-jump="${s.index}" aria-label="${s.label}" aria-pressed="${i===idx}">${s.svg}</button>`).join('')
    const spotlight=idx<u.visible?String(status.index):'more'
    const b=stage.querySelector(`[data-unit="${u.pid}"] [data-i="${spotlight}"]`)
    stage.querySelector('.rail button[aria-pressed=true]')?.removeAttribute('aria-pressed')
    if(b)b.setAttribute('aria-pressed','true')
    const panel=$('#detail')||document.createElement('aside')
    panel.id='detail'
    background()
    panel.removeAttribute('style')
    let scrollable=false
    if(plan==='a'&&window.innerWidth>=761){
      const [x,y,w,h]=FieldProof.feet[shotKey].dock
      panel.style.cssText=`left:${x}px;top:${y}px;width:${w}px;height:${h}px`
      panel.className=w<330?'narrow':''
      if(items.length*30>w-(w<330?172:186))panel.classList.add('stacked')
      scrollable=items.length*30>w-12
    }else panel.className=scenario==='aim'?'aim':frames[shotKey].w<1100?'narrow':''
    panel.setAttribute('aria-label','状态详情')
    const arrow=dir=>scrollable?`<button class="cycle" data-jump="${items[(idx+dir+items.length)%items.length].index}" aria-label="${dir<0?'上一项':'下一项'}">${dir<0?'‹':'›'}</button>`:''
    panel.innerHTML=`<div class="peektop"><strong>${u.name}</strong>
      <div class="tabs">${nav}</div><b>${idx+1}/${items.length}</b>
      <button data-close aria-label="关闭详情">×</button>${arrow(-1)}${arrow(1)}</div>
      <div class="peekbody" tabindex="0" aria-live="polite" style="--tone:${status.tone}">
      <div class="peektitle">${status.svg}<strong>${status.label}</strong><b>${status.units}</b></div>
      ${status.source?`<div class="source">${status.source}</div>`:''}<p>${status.effect}</p></div>`
    if(window.innerWidth<761)clip.after(panel)
    else $('.layers').append(panel)
    const tab=panel.querySelector('[aria-pressed=true]')
    tab.parentNode.scrollLeft=tab.offsetLeft-tab.parentNode.clientWidth/2+tab.offsetWidth/2
    if(keepFocus)tab.focus({preventScroll:true})
  }
  function changeScene(id){
    scenario=id
    focus=id==='aim'?{pid:2,index:3}:null
    $('#detail')?.remove()
    draw()
  }
  function choose(key){
    if(key!=='base')last=key
    plan=key
    draw()
  }
  function next(n) {changeScene(list[(list.indexOf(scenario)+n+list.length)%list.length])}
  function switchPage(id) {
    page=id
    for(const el of document.querySelectorAll('main>section'))el.hidden=el.id!==id
    $('.opts').hidden=id!=='battle'
    press('page',id)
    if(id==='battle')fit()
    if(id==='collection')book()
  }
  function book(){
    press('art',atlas)
    if($('#library').dataset.art!==atlas) {
      $('#library').innerHTML=rules.map(r=>`<button data-mark="${r.field}">${sprite(r,atlas==='base')}<span>${r.label}</span></button>`).join('')
      $('#library').dataset.art=atlas
    }
    press('mark',selected)
    const r=rules.find(t=>t.field===selected)
    const svg=sprite(r,atlas==='base')
    $('#legend').innerHTML=`<h3>${r.label}</h3><div class="enlarged">${svg}</div><dl>${[16,19,24].map(s=>`<div><dt>${s} px</dt><dd style="--p:${s}px">${svg}${svg}</dd></div>`).join('')}</dl><p>${r.effect}</p>`
  }
  document.addEventListener('click',e=>{
    const b=e.target.closest('button')
    if(!b){
      if(focus&&!e.target.closest('#detail,select'))closeDetail()
      return
    }
    const d=b.dataset
    if(d.page)switchPage(d.page)
    if(d.design)choose(d.design)
    if(d.scene)changeScene(d.scene)
    if(d.step)next(+d.step)
    if(b.id==='compare')choose(plan==='base'?last:'base')
    if(b.id==='native'){native=!native;fit()}
    if(d.i){
      const pid=Number(b.closest('.rail').dataset.unit)
      const u=model.find(t=>t.pid===pid)
      const index=d.i==='more'?order(u)[u.visible].index:Number(d.i)
      if(b.getAttribute('aria-pressed')==='true')closeDetail()
      else{focus={pid,index};showDetail()}
    }
    if(d.jump){focus.index=+d.jump;showDetail(e.detail===0)}
    if('close' in d)closeDetail(true)
    if(d.art){atlas=d.art;book()}
    if(d.mark){selected=d.mark;book();if(window.innerWidth<761)$('#legend').scrollIntoView({block:'nearest'})}
  })
  document.addEventListener('keydown',e=>{
    if(page!=='battle'||e.target.matches('select,input')||e.metaKey||e.ctrlKey||e.altKey)return
    if(e.key==='Escape')return closeDetail(true)
    if(e.key.toLowerCase()==='r'&&!e.repeat)choose(plan==='base'?last:'base')
    if(e.key==='ArrowRight'||e.key==='ArrowLeft'){
      e.preventDefault()
      const d=e.key==='ArrowRight'?1:-1
      if(!focus)return next(d)
      const all=order(model.find(t=>t.pid===focus.pid))
      focus.index=all[(all.findIndex(t=>t.index===focus.index)+d+all.length)%all.length].index
      showDetail(true)
    }
  })
  $('#res').onchange=e=>{resolution=e.target.value;draw()}
  const designs=['base',...SealResults.choices]
  $('#choices').innerHTML=designs.map(k=>`<button data-design="${k}">${k!=='base'?'<b>'+k.toUpperCase()+'</b>':''}${plans[k]}</button>`).join('')
  $('#cases').innerHTML=list.map(k=>`<button data-scene="${k}">${scenes[k]}</button>`).join('')
  $('#review').innerHTML='<p>以下记录对应此前的血条下沿版。当前战场已更新为水平血槽与脚下回锋，手势使用与猜拳一致的新手套。</p>'+SealResults.report
  $('#compare').hidden=designs.length===1
  new ResizeObserver(fit).observe(clip)
  window.addEventListener('resize',()=>{if(focus&&page==='battle')showDetail()})
  switchPage(['collection','review'].includes(params.get('page'))?params.get('page'):'battle')
  draw()
})()
