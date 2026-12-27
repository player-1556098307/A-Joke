(() => {
  const art = file => `../../assets/sky/${file}.png`
  const picture = (cls,file) => `<img class="c-${cls}" src="${art(file)}" alt="" draggable="false">`
  const mark = (box,content) => `<svg viewBox="${box}" fill="none" aria-hidden="true">${content}</svg>`
  const back = (K,to) => `<button class="c-small c-back" data-do="${to}">${K.icon('back',18)}返回</button>`
  const ticket = (action,icon,text,tone='') => `<button data-do="${action}" class="c-pass ${tone}">${icon}${text}<i></i></button>`
  const tide = () => mark('0 0 960 540',`
    <defs><path id="c-fish" d="M0 0Q10 -6 17 -1L24 -4L22 0L24 4L17 1Q10 6 0 0" fill="currentColor"/></defs>
    <g color="#082b3d" opacity=".75">${[[177,40,1],[208,48,.8],[226,31,.9],[244,59,1],[273,40,1.1],[286,67,.75],[304,49,.7],[320,70,.65],[341,55,.45],[617,101,.8],[648,85,1],[668,110,.7],[672,68,1],[690,94,.8],[708,77,1.2],[735,55,.8],[754,77,.65],[768,46,.75],[799,63,.62]].map(([x,y,r])=>`<use href="#c-fish" transform="translate(${x} ${y}) scale(${r}) rotate(-7)"/>`).join('')}</g>
    <g transform="translate(480 234)" stroke="#93f6df">
      <circle r="250" opacity=".35" stroke-dasharray="1 4" stroke-width="5"/>
      <circle r="242" opacity=".33"/>
      <circle r="204" opacity=".48" stroke-dasharray="70 16 277 65" stroke-width="1.5"/>
      <circle r="189" stroke-dasharray="80 60 160 70 35 4 130 34" stroke-width="5" transform="rotate(-22)"/>
      <circle r="178" stroke="#ffecd0" stroke-width="1.5"/>
    </g>`)
  function result(s,K) {
    const {title,winner,summary,players} = K.outcome(s)
    const star = players[0], net = s.mode==='net'
    const seats = players.map((p,i)=>{
      const side = i < Math.ceil(players.length/2) ? 'left' : 'right'
      const j = i%Math.ceil(players.length/2)
      const y = 234 + (j - (Math.ceil(players.length/2)-1)/2)*95
      const x = 16 + ((y-234)/144)**2*45
      return `<button class="c-seat c-${side} ${p.won?'c-won':''} ${p.me?'c-me':''}" data-do="stats:${p.id}" style="top:${y-36}px;${side}:${x}px">
        <span class="c-id">${p.won?K.icon('trophy',20):p.seat+'席'}</span>
        <span class="c-score"><strong>${K.e(p.name)}${p.me?'<b>我</b>':''}</strong><span>${K.e(p.status)}</span>
          <span class="c-numbers">命中 <em>${p.hits}</em>　伤害 <em>${p.damage}</em></span></span>
        <span class="c-pic">${K.face(p.id,71)}</span></button>`
    }).join('')
    return `<div class="c-result c-${s.result}">
      ${picture('surf','menu/caustics')}${picture('bell','menu/medusa')}${picture('bell2','menu/medusa')}${picture('bell3','menu/medusa')}
      <div class="c-halo"></div><div class="c-tide">${tide()}</div>
      ${star?`<button class="c-hero" data-do="stats:${star.id}" aria-label="查看${K.e(star.name)}的战绩">${K.hero(star.id,354,434)}</button>`:''}
      <div class="c-summary">${K.e(summary)}</div>
      <div class="c-finish"><h1 class="${title.length>3?'c-long':''}">${K.e(title)}</h1>
        ${winner?`<div class="c-banner">${star?.won?K.icon('trophy',23):''}${K.e(winner)}${star?.won&&star.me&&s.result!=='team'?'<b>我</b>':''}</div>`:''}
      </div>${seats}
      <div class="c-actions">${net?'':`<button class="c-small" data-do="M02">${K.icon('home',19)}主菜单</button><button class="c-small" data-do="C01">${K.icon('users',20)}更换角色</button>`}
        ${ticket('R05',K.icon('chart',24),'查看战报')}${net?ticket('N01',K.icon('phone',25),'返回大厅','c-red'):ticket('again',K.icon('repeat',26),'再战一局','c-red')}
      </div></div>`
  }

  const modeIcon = (K,mode,size) => K.icon(mode.includes('尖塔')?'tower':mode.includes('2')?'users':'sword',size)
  function lobby(s,K) {
    const {rooms,page,total} = K.list(s)
    const input = (name,hint,max) => `<input data-field="${name}" value="${K.e(s[name])}" placeholder="${hint}" aria-label="${hint}" maxlength="${max}" autocomplete="off" ${name==='code'?'inputmode="numeric"':''}>`
    const adjust = (key,d,disabled) => `<button data-do="${key}:${d}" aria-label="${key==='limit'?(d===1?'增加人数':'减少人数'):(d===1?'下一页':'上一页')}" ${disabled?'disabled':''}>${K.icon(key==='limit'?(d===1?'plus':'minus'):(d===1?'next':'back'),20)}</button>`
    const list = rooms.map((r,i)=>{
      const open = r.state==='可加入'
      return `<button class="c-room" data-do="room:${r.code}" title="${K.e(r.name)} · ${r.code}" style="--offset:${[30,11,4,11,30][i]}px" ${open?'':'disabled'}>
        <span class="c-mode">${modeIcon(K,r.mode,27)}</span>
        <span class="c-address"><strong>${K.e(r.name)}</strong><span>${r.code}</span></span>
        <span>${K.e(r.mode)}</span><span class="c-count">${r.n} / ${r.max}</span>
        <span class="c-state">${K.e(r.state)}${open?K.icon('next',16):''}</span></button>`
    }).join('')
    return `<div class="c-lobby">
      ${picture('atlas','interface/cloud_bridge')}
      <div class="c-arch"></div>
      <div class="c-head">${back(K,'M02')}<h1>联机大厅</h1>
        <label>昵称${input('nick','玩家昵称',14)}</label>
        <button class="c-small" data-do="server">${K.icon('adjust',19)}服务器</button>
      </div>
      <div class="c-public">
        <div class="c-tools"><label>${K.icon('search',19)}${input('query','搜索房间名或房间码',40)}</label>
          <button class="c-small" data-do="filter">${K.icon('adjust',17)}${K.e(s.filter)}</button>
          <button class="c-small" data-do="refresh">${K.icon('refresh',17)}刷新</button>
        </div>
        <div class="c-rooms">${list||`<div class="c-none"><strong>${s.query?'没有匹配的房间':'暂无公开房间'}</strong>可直接建房，邀请好友加入</div>`}</div>
        <div class="c-pager">${adjust('page',-1,page<=1)}<span>${page} / ${Math.max(1,total)}</span>${adjust('page',1,page>=total)}</div>
      </div>
      <div class="c-host">
        <div class="c-limit"><h2>点击模式建房</h2><span>混战上限</span>${adjust('limit',-1,s.limit<=2)}<strong>${s.limit}</strong>${adjust('limit',1,s.limit>=8)}</div>
        <div class="c-modes">${ticket('host:ffa',modeIcon(K,'自由混战',28),'自由混战','c-red')}${ticket('host:2v2',modeIcon(K,'2 对 2',28),'2 对 2')}</div>
        <div class="c-code"><label>房间码${input('code','6 位房间码',6)}</label><button data-do="join">加入${K.icon('next',20)}</button></div>
      </div></div>`
  }

  const quill = mark('0 0 46 46',`<path d="M6 42L28 17L12 31Q13 20 22 13L24 19L25 10L40 4Q40 12 35 20L28 22H34L29 28L17 32L8 43Z" fill="currentColor"/>`)
  function gate(s,K) {
    const lines=K.lines(s), end=s.line>=lines.length
    const speech=K.e(lines[s.line]||'').replace(/^(（[^）]*）)\n\n(.+)$/,'<em>$1</em><strong>$2</strong>')
    return `<div class="c-gate">
      ${picture('vision',end?'tower_entry':'gatekeeper')}
      ${back(K,'T01')}
      ${end?ticket('enterTower',K.icon('tower',31),'进入尖塔','c-gold'):`
        <button class="c-small c-skip" data-do="skip">跳过${K.icon('next',18)}</button>
        <button data-do="advance" class="c-dialogue">
          <span class="c-page">${mark('0 0 960 180',`<path d="M0 18L397 30L480 39L563 30L960 18V180H0Z" fill="#110e21" fill-opacity=".87"/>
            <g stroke="#efbd6f"><path d="M0 18L397 30L480 39L563 30L960 18"/><path d="M0 22L398 34L480 42L562 34L960 22" opacity=".42"/><path d="M448 34L470 32L480 20L490 32L512 34M461 37L480 48L499 37"/><path d="M480 26L485 34L480 42L475 34Z" fill="#ffe0a1"/></g>`)}</span>
          <span class="c-author">${quill}神官 · 梅塔特隆</span>
          <span class="c-speech">${speech}</span>
          <span class="c-leaves" aria-label="第 ${s.line+1} / ${lines.length} 句">${lines.map((_,i)=>`<i class="${s.line===i?'c-current':s.line>i?'c-read':''}"></i>`).join('')}</span>
          <span class="c-more">继续${K.icon('next',20)}</span>
        </button>`}
      </div>`
  }

  function forge(s,K) {
    const skill=K.forge.find(sk=>sk.index===s.forge)
    const detail=sk=>K.e(sk.desc).replace(/造成|分身|额外|聚气/g,word=>`<span>${word}</span>`)
    const pick=skill?K.targets.map(t=>`<button class="c-enemy" data-do="forgeTarget:${t.id}">
      ${K.face(t.id,53)}<span><strong>${K.e(t.name)}</strong><span>${t.hp} / ${t.max}</span><i style="--hp:${100*t.hp/t.max}%"></i></span>
    </button>`).join(''):K.forge.map(sk=>`<button class="c-skill" data-do="forge:${sk.index}">
      <span class="c-ability">${K.skill('mightgai',sk.index,51)}</span><strong>${K.e(sk.name)}</strong><span class="c-detail">${detail(sk)}</span>
      <b>${sk.target?'选择目标':'直接施放'}${K.icon('next',16)}</b></button>`).join('')
    const phase='圣剑锻造 · '+(skill?skill.name+' · 选择目标':'选择技能')
    return `<div class="c-arena" inert>${K.battle(s,{phase})}</div><div class="c-forge" role="dialog" aria-modal="true" aria-label="${phase}，剩余 ${s.seconds} 秒">
      <div class="c-forgeinfo">
        <div class="c-link"><span class="c-mask">${K.face('caster',75)}<b>卡斯特（我）</b><strong>决策</strong></span>
        ${K.icon('arrow',34)}
        <span class="c-mask">${K.face('mightgai',75)}<b>迈特凯</b><strong>施放</strong></span></div>
        <p>免费施放一次，不占限定次数</p>
      </div>
      <div class="c-pick">
        ${skill?`<div class="c-step"><button data-do="forgeBack" class="c-small">${K.icon('back',19)}返回上一步</button><h2>${K.skill('mightgai',skill.index,29)}${K.e(skill.name)} · 不受距离限制</h2></div>`:''}
        <div class="c-options ${skill?'c-enemies':''}">${pick}</div>
      </div></div>`
  }
  window.VARIANTS.c=(id,s,K)=>({R04:result,N01:lobby,T06:gate,D14:forge}[id]?.(s,K))
})()
