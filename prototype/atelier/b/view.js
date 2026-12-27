(() => {
  const seal = n => `<i class="bp-seal bp-seal${n}" aria-hidden="true"></i>`
  const button = (action, content, style, disabled=false, title='') =>
    `<button data-do="${action}" class="${style}"${disabled?' disabled':''}${title?` aria-label="${title}" title="${title}"`:''}>${content}</button>`
  const ticket = (action, content, style='', disabled=false) => button(action, `${content}<i></i>`, 'bp-ticket '+style, disabled)
  const cut = (text, style='') => `<span class="bp-cut ${style}"><span>${text}</span></span>`
  const pair = n => String(n).padStart(2,'0')
  const sun = `<div class="bp-sun"><i></i><svg viewBox="0 0 360 360" fill="none" aria-hidden="true">
    <circle cx="180" cy="180" r="168" stroke="currentColor" stroke-width="2"/>
    <circle cx="180" cy="180" r="177" stroke="var(--foam)" stroke-width="5" stroke-dasharray="220 100 350 60"/>
    <path d="M9 156C15 88 65 34 124 15 M273 328Q343 280 355 200" stroke="var(--paper)" stroke-width="2"/>
  </svg></div>`

  function results(s,K){
    const {e,icon}=K, {title,winner,players,summary}=K.outcome(s)
    const hero=players[0], online=s.mode==='net', rowH=Math.min(62,Math.floor(312/Math.max(1,players.length)))
    const lines=players.map(p=>button('stats:'+p.id,`
      <span class="bp-seat">${pair(p.seat)}</span>
      <span class="bp-face">${K.face(p.id,Math.min(54,rowH+4))}</span>
      <span class="bp-name">${e(p.name)} ${p.me?'<b>我</b>':''}</span>
      <span>${p.hits}</span><span>${p.damage}</span>
      <span class="bp-state">${p.won?icon('trophy',17):''}${e(p.status)}</span>${icon('next',15)}`,
      'bp-row'+(p.won?' bp-won':'')+(p.me?' bp-me':''))).join('')
    return `<div class="bp-end bp-${s.result}">
      <div class="bp-light"></div>
      <div class="bp-celebrate">
        ${sun}
        ${hero?`<div class="bp-figure">${K.hero(hero.id,396,469)}</div>`:seal(0)}
        <div class="bp-verdict">
          <div class="bp-stamp ${title.length>2?'bp-long':''}">${e(hero?title:winner)}</div>
          ${hero&&winner?cut((hero.won?icon('trophy',23):'')+e(winner),'bp-victor'):''}
        </div>
      </div>
      <section class="bp-ledger bp-paper" style="--row:${rowH}px">
        <header>${seal(0)}<strong>对战结算</strong><span>${e(summary)}</span></header>
        ${hero?`<div class="bp-columns"><span>席</span><span></span><span>角色</span><span>命中</span><span>伤害</span><span>结果</span></div>${lines}`:
        `<div class="bp-nodata">${icon('book',46)}<span>未记录本局数据</span></div>`}
      </section>
      <nav class="bp-endnav">
        ${online?'':button('M02',icon('home',20)+'主菜单','bp-quiet')+button('C01',icon('users',21)+'更换角色','bp-quiet')}
        ${button('R05',icon('chart',23)+'查看战报','bp-report',!hero)}
        ${online?ticket('N01',seal(1)+'返回大厅'):ticket('again',icon('repeat',27)+'再战一局')}
      </nav>
    </div>`
  }

  function lobby(s,K){
    const {e,icon}=K, {rooms,page,total}=K.list(s)
    const field=(id,label,extra='')=>`<input aria-label="${label}" data-field="${id}" value="${e(s[id])}" placeholder="${label}" autocomplete="off" ${extra}>`
    const rows=rooms.map(r=>{
      const full=r.state!=='可加入'
      const label=e(`${r.name} · ${r.code} · ${r.mode} · ${r.n}/${r.max} · ${r.state}`)
      return button('room:'+r.code,`
        <i class="bp-roomicon">${r.mode.includes('尖塔')?seal(2):r.mode.includes('2')?icon('sword',27):seal(0)}</i>
        <span class="bp-roomname"><strong>${e(r.name)}</strong><small>${e(r.code)}</small></span>
        <span>${e(r.mode)}</span>
        <span class="bp-count">${r.n} / ${r.max}</span>
        <span class="bp-join">${e(r.state)}${full?'':icon('next',18)}</span>`,
        'bp-room',full,label)
    }).join('')
    return `<div class="bp-lobby">
      <header class="bp-lobbytop">
        ${button('M02',icon('back',19)+'返回','bp-quiet')}
        ${cut('联机大厅','bp-lobbytitle')}
        <label>昵称 ${field('nick','玩家昵称','maxlength="14"')}</label>
        ${button('server',icon('adjust',19)+'服务器','bp-quiet')}
      </header>
      <section class="bp-rooms">
        <div class="bp-search">
          <label>${icon('search',20)}${field('query','搜索房间名或房间码','maxlength="40"')}</label>
          ${button('filter',e(s.filter)+icon('repeat',16),'bp-filter')}
          ${button('refresh',icon('refresh',18)+'刷新','bp-refresh')}
        </div>
        <div class="bp-list">${rows||`<div class="bp-noroom">${seal(1)}没有匹配的房间</div>`}</div>
        <nav class="bp-pages">
          ${button('page:-1',icon('back',18)+'上一页','bp-quiet',page<=1)}
          <span>${page}　/　${total}</span>
          ${button('page:1','下一页'+icon('next',18),'bp-quiet',page>=total)}
        </nav>
      </section>
      <section class="bp-agency bp-paper">
        <div class="bp-call">${seal(1)}</div>
        <h2>点击模式建房</h2>
        <div class="bp-limit">混战人数上限
          ${button('limit:-1',icon('minus',20),'',s.limit<=2,'减少人数上限')}
          <strong>${s.limit}</strong>
          ${button('limit:1',icon('plus',20),'',s.limit>=8,'增加人数上限')}
        </div>
        <div class="bp-create">
          ${ticket('host:ffa',seal(0)+'自由混战')}${ticket('host:2v2',icon('sword',22)+'2 对 2','bp-alt')}
        </div>
        <div class="bp-code">
          <h3>房间码直连</h3>
          ${field('code','6 位房间码','maxlength="6" inputmode="numeric"')}
          ${button('join','加入'+icon('next',18),'bp-codego')}
        </div>
      </section>
    </div>`
  }

  function gate(s,K){
    const {e,icon}=K, lines=K.lines(s), line=lines[s.line]
    const back=button('T01',icon('back',19)+'返回','bp-quiet bp-gateback')
    if(line===undefined) return `<div class="bp-gate bp-arrive">${back}
      ${ticket('enterTower',seal(2)+'进入尖塔','bp-go')}
    </div>`
    const [aside,reply]=line.split('\n\n')
    const copy=reply?`<span class="bp-aside">${e(aside)}</span>\n\n<strong>${e(reply)}</strong>`:e(line)
    const ink=`<span class="bp-signature"><i></i><b>神官 · 梅塔特隆</b><i></i></span>`
    const markers=lines.map((_,i)=>`<i class="${s.line===i?'current':i<s.line?'done':''}"></i>`).join('')
    return `<div class="bp-gate">
      ${back}
      ${button('skip','跳过'+icon('next',18),'bp-quiet bp-skip')}
      <div class="bp-halo"></div>
      ${button('advance',`${ink}
        <span class="bp-lines ${reply?'bp-pause':''}">${copy}</span>
        <span class="bp-progress" aria-hidden="true">${markers}</span>
        <span class="bp-next">继续${icon('next',19)}</span>`,'bp-dialogue')}
    </div>`
  }

  function forge(s,K){
    const {e,icon}=K, player=K.forgePlayer(s), choices=K.forgeSkills(s)
    const current=choices.find(f=>f.index===s.forge), options=current?K.forgeOptions(s):[]
    const seatTag=n=>`<em class="bp-forgeseat">${n+1}席</em>`
    const mirror=s.fight?.team.some(p=>p.id===player.id&&p.seat!==player.seat)
    const actors=`<div class="bp-pair">
      <div>${K.face('caster',80)}<b>卡斯特 · 我</b><span>决策者</span></div>
      ${icon('arrow',32)}
      <div>${K.face(player.id,80)}${mirror?seatTag(player.seat):''}<b>${e(player.name)}</b><span>施放者</span></div>
    </div>`
    const skills=choices.map(f=>button('forge:'+f.index,`
      <span class="bp-art">${K.art(f.art,55)}</span>
      <strong class="${f.name.length>4?'bp-long':''}">${e(f.name)}</strong>
      <span>${e(f.desc).replace('额外 +1','<span class="bp-bonus">额外 +1</span>')}</span>
      <b>${f.target?'选择目标':'直接施放'} ${icon(f.target?'next':'check',16)}</b>`,'bp-skill'+(f.target?'':' bp-instant'))).join('')
    const targets=options.map(t=>button('forgeTarget:'+(t.key||t.id),`
      ${K.face(t.id,62)}<strong>${e(t.name)}</strong>
      <span>${t.hp} / ${t.max}</span>
      <i style="--hp:${100*t.hp/t.max}%"></i>${t.key?.startsWith('seat-')?seatTag(t.seat):''}`,'bp-target')).join('')
    const cast=current&&options.length<=3?`<div class="bp-chosen">${K.art(current.art,55)}<strong>${e(current.name)}</strong>${icon('arrow',27)}</div>`:''
    const phase='圣剑锻造 · '+(current?e(current.name)+' · 选择目标':'选择技能')
    return `<div inert>${K.battle(s,{phase})}</div>
      <div class="bp-veil"></div>
      <section class="bp-forge" role="dialog" aria-label="圣剑锻造" aria-modal="true">
        ${actors}
        ${current?button('forgeBack',icon('back',18)+'返回选技能','bp-quiet bp-forgeback'):'<div class="bp-cost">免费施放一次，不占用限定次数</div>'}
        <div class="bp-decision ${!current&&choices.length>3?'bp-compact':''}">${current?cast+(targets||'<span>暂无可选目标</span>'):skills}</div>
      </section>`
  }

  function drafting(s,K,head,body,action){
    const {accent,pigment}=K.theme(s)
    return `${K.selection(s,true)}
      <div class="bp-draft" style="--foam:${accent};--red:${pigment}">
        <header>${head}</header>
        <section class="bp-stubs">${body}<div class="bp-launch">${action}</div></section>
      </div>`
  }

  function room(s,K){
    const {e,icon}=K, group=K.members(s), team=s.kind==='2v2', count=group.filter(Boolean).length
    const small=group.length>4, full=group.length===count, can=K.canStart(s)
    const head=button('leaveRoom',icon('back',18)+'离开','bp-quiet')+cut('联机房间')+
      `<span>${team?'2 对 2':'自由混战'}<b>${count} / ${group.length} 人</b></span>`+
      button('roomCopy',`房间码 <strong>${e(s.roomCode)}</strong>${icon('copy',17)}`,'bp-roomcode')+
      button('N08',icon('clock',18)+'时限','bp-quiet')+
      button('N09',icon('chat',19)+'聊天'+(s.unread?`<b>${s.unread}</b>`:''),'bp-quiet bp-chat')
    const seats=group.map((p,i)=>{
      const index=team?(i<2?'甲':'乙'):pair(i+1)
      const label=`<i class="bp-index ${team&&i>1?'bp-foe':''}">${index}${p?.me?'<em>我</em>':''}</i>`
      if(!p)return button('seat:'+i,label+'空席','bp-pass bp-open',true)
      const state=p.host?'房主':p.ai?'AI':(p.me?s.ready:p.ready)?'就绪':'待定'
      const name=p.id?CAST[p.id].name:'未选角色'
      const nick=e(p.nick)
      const status=p.disconnected?'重连中':s.swap===i?'换位':state
      return button('seat:'+i,`${label}${p.id?K.face(p.id,small?39:51):icon('users',28)}
        <span><small>${nick}</small><strong>${name}</strong></span><b>${status}</b>`,
        'bp-pass'+(p.me?' bp-mine':'')+(s.swap===i?' bp-swap':'')+(p.disconnected?' bp-rejoin':''),false,`${index} · ${p.me?'我 · ':''}${nick} · ${name} · ${status}`)
    }).join('')
    const hint=s.swap>=0?'点另一座位交换':!can?(s.host&&count<(team?4:2)?'等待更多玩家':!s.host?'请选择角色':'等待玩家准备'):s.host?'点击座位换位':'换角色将取消准备'
    const add=s.host&&!full&&s.swap<0?button('addAI',icon('plus',17)+'添加 AI','bp-add'):`<span>${hint}</span>`
    const start=s.host?'开始对战':s.ready?'取消准备':'准备'
    const action=add+ticket('roomStart',(s.host?seal(0):icon('check',23))+start,'',!can)
    return drafting(s,K,head,`<div class="bp-members ${small?'bp-packed':''}" style="--cols:${small?4:group.length}">${seats}</div>`,action)
  }

  function squad(s,K){
    const {e,icon}=K, group=K.squad(s), count=group.filter(Boolean).length
    const edit=!s.coop||s.host, start=edit&&group.some(p=>p?.me&&p.id)
    const head=button('towerBack',icon('back',18)+'返回','bp-quiet')+cut('慈悲尖塔')+
      `<span>${s.coop?'合作房间':'组队'}<b>${count} / 3 人</b></span>`+
      (s.coop?button('towerCopy',`房间码 <strong>${e(s.roomCode)}</strong>${icon('copy',17)}`,'bp-roomcode')+
        button('towerLeave',icon('back',17)+'离开房间','bp-quiet'):
        (s.saved?button('towerResume',icon('play',17)+`继续第 ${s.saved} 层`,'bp-continue'):'')+
        button('towerCreate',icon('plus',17)+'创建房间','bp-quiet')+
        button('T04',icon('users',19)+'加入房间','bp-quiet'))
    const slots=group.map((p,i)=>{
      const change=edit&&(!s.coop||i===(p?count-1:count)), active=s.slot===i
      const who=!p?'空位':p.ai?'AI':p.me?(p.host&&s.coop?'我 · 房主':'我'):(p.host?'房主 · ':'')+e(p.nick)
      const name=p?.id?CAST[p.id].name:p?'未选角色':s.coop?'等待加入':'选择角色'
      return `<div class="bp-slot${active?' bp-mine':''}${s.swap===i?' bp-swap':''}${p?'':' bp-open'}">
        ${button('slot:'+i,`${p?.id?K.face(p.id,63):icon('users',34)}
          <span><small>${i+1}　${who}</small><strong>${name}</strong></span>`,
          'bp-place',s.coop&&!p,`第 ${i+1} 位 · ${who} · ${name}`)}
        ${edit?`<div>
          ${!p||p.ai?button('toggleAI:'+i,p?'移除 AI':'添加 AI','bp-toggle',!change):''}
          ${button('towerSwap:'+i,s.swap===i?'取消':'换位','bp-switch',s.coop&&!p)}
        </div>`:''}
      </div>`
    }).join('')
    const hint=s.swap>=0?'再点另一站位换位':!edit?'点选自己的角色':!start?'请选择角色':s.coop?'未选角色将随机分配':'点选站位更换角色'
    return drafting(s,K,head,`<div class="bp-party">${slots}</div>`,
      `<span>${hint}</span>`+ticket('towerBegin',seal(2)+(!edit?'等待房主':'开始闯关'),'',!start))
  }

  function track(s){
    return `<div class="bp-floors">${Array.from({length:16},(_,i)=>
      `<span class="${i+1<s.floor||s.id==='T14'&&s.won?'done':i+1===s.floor?'current':''}" style="--n:${i}">${i+1}</span>`
    ).join('')}</div>`
  }

  function tower(s,K){
    const {e,icon}=K
    return `<div class="bp-tower">${K.towerField(s)}
      <div class="bp-watch">
        <span>${seal(2)}<b>第 ${s.floor} 层</b></span>
        <strong>${e(K.guard(s))}</strong>
        ${track(s)}
      </div>
      <div class="bp-gifts">${s.gifts.length?button('T11',icon('book',19)+'祝福 <b>'+s.gifts.length+'</b>','bp-quiet'):''}</div>
    </div>`
  }

  function summit(s,K){
    const {e,icon}=K, party=K.towerStats(s)
    const quotes=['塔会记住你怕什么。你越怕，它越往下长。','每个死人都说下次能行。','你欠这塔的次数，还没还清。']
    const line=s.won?'你是第一百零七人中，第一个走出来的人。':quotes[s.deaths%3]
    const title=s.won?'征服尖塔':`第 ${s.floor} 层 · 挑战结束`
    return `<div class="bp-summit ${s.won?'bp-conquer':'bp-fall'}">
      <div class="bp-skyline"></div><div class="bp-keeper"></div>
      <section class="bp-quote">
        <span>神官 · 梅塔特隆</span>
        <p>${e(line)}</p>
      </section>
      <section class="bp-reckoning">
        <header>
          <div class="bp-crown">${K.cell('blessing_end',s.won?2:3,2,2,126)}</div>
          <div>
            <small>慈悲尖塔　/　累计阵亡 ${s.deaths} 次</small>
            <h1>${title}</h1>
            <span>守层者　${e(K.guard(s))}</span>
          </div>
        </header>
        <div class="bp-chart bp-paper">
          <div class="bp-progressline">
            ${s.won?`<strong>${icon('check',18)}16 层全通</strong>`:`<strong>止步第 ${s.floor} 层</strong>已通过 ${s.floor-1} / 16 层`}
            <span><i></i>精英层<i></i>首领层</span>
          </div>
          ${track(s)}
          <div class="bp-tally bp-labels"><span>成员</span><span>猜拳获胜</span><span>伤害</span><span>承伤</span><span>抵挡</span><span>治疗</span></div>
          ${party.map(p=>`<div class="bp-tally ${p.me?'bp-human':''}">
            <span>${p.id?K.face(p.id,45):''}${e(p.name)}${p.me?'<b>我</b>':''}</span>
            <strong>${p.wins}</strong><strong>${p.damage}</strong><strong>${p.taken}</strong><strong>${p.block}</strong><strong>${p.heal}</strong>
          </div>`).join('')}
        </div>
        <nav>${button('M02',icon('home',19)+'返回主菜单','bp-quiet')}${ticket('regroup',seal(2)+'重新组队')}</nav>
      </section>
    </div>`
  }

  window.VARIANTS.b=(id,s,K)=>{
    switch(id){
      case 'R04': return results(s,K)
      case 'N01': return lobby(s,K)
      case 'T06': return gate(s,K)
      case 'D14': return forge(s,K)
      case 'N04': return room(s,K)
      case 'T01': return squad(s,K)
      case 'T08': return tower(s,K)
      case 'T14': return summit(s,K)
    }
  }
})()
