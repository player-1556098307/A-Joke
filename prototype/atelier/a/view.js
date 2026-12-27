(() => {
  const key = (action, body, cls = '', disabled = false, label = '') =>
    `<button class="a-key ${cls}" data-do="${action}" ${disabled ? 'disabled' : ''} ${label ? 'aria-label="'+label+'"' : ''}>${body}</button>`
  const ticket = (K,action,label,icon,cls='') =>
    key(action,`<span>${K.icon(icon,24)}${label}</span><i>${K.icon('next',16)}</i>`,'a-ticket '+cls)
  const back = (K,id) => key(id,K.icon('back',19)+'返回','a-small a-back')

  function sun() {
    return `<svg class="a-sun" viewBox="0 0 500 500" aria-hidden="true">
      <defs>
        <pattern id="a-halftone" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(15)"><circle r="1.1" cx="2" cy="2" fill="#ffdf9d"/></pattern>
        <linearGradient id="a-vermilion" x1="0" y1="0" x2=".25" y2="1"><stop stop-color="#ffad4e"/><stop offset=".52" stop-color="#dc482a"/><stop offset="1" stop-color="#8d281d"/></linearGradient>
        <clipPath id="a-window"><circle cx="250" cy="250" r="211"/></clipPath>
      </defs>
      <g fill="none" stroke="#ffe3a5">
        <circle cx="250" cy="250" r="223" opacity=".78"/>
        <circle cx="250" cy="250" r="230" stroke-width="3" stroke-dasharray="199 280 35 16 35 16 35 700" transform="rotate(-48 250 250)"/>
        <circle cx="250" cy="250" r="217" stroke-width="3" stroke-dasharray="1 7" opacity=".62"/>
      </g>
      <g clip-path="url(#a-window)">
        <circle cx="250" cy="250" r="211" fill="url(#a-vermilion)"/>
        <path d="M263 256 451 8 475 34Z M263 256 500 69 500 107Z M263 256 500 179 500 198Z M263 256 500 248 500 299Z M263 256 500 345 500 355Z M263 256 81 0 99 0Z M263 256 0 49 0 93Z M263 256 0 133 0 157Z M263 256 0 213 0 247Z M263 256 0 299 0 373Z" fill="#ffedb9" opacity=".38"/>
        <path d="M0 273 457 50 485 173 0 417Z M0 434 492 250 480 511 0 486Z" fill="url(#a-halftone)" opacity=".62"/>
      </g>
    </svg>`
  }

  function result(s,K) {
    const {title,winner,summary,players} = K.outcome(s)
    const lead = players[0]
    const multi = players.filter(p=>p.won).length > 1
    const rows = players.map(p=>key('stats:'+p.id,`
      <span class="a-player-face">${K.face(p.id,42)}</span>
      <span class="a-player-name">${K.e(p.name)}${p.me?'<i>我</i>':''}</span>
      <span class="a-status">${p.won?K.icon('trophy',17):''}${K.e(p.status)}</span>
      <b>${p.hits}</b><b>${p.damage}</b>${K.icon('next',14)}`,
      'a-row'+(p.won?' won':'')+(p.me?' me':''))).join('')
    return `<div class="a-screen a-result ${s.result}">
      <div class="a-art">${sun()}${lead?'<div class="a-model">'+K.hero(lead.id,407,526)+'</div>':'<div class="a-empty-emblem">'+K.icon('trophy',155)+'</div>'}</div>
      <div class="a-victory">
        <strong class="${title.length>2?'long':''}">${K.e(title)}</strong>
        ${winner?`<div class="a-winner ${multi?'multi':''}">${lead?.won?K.icon('trophy',26):''}<span>${K.e(winner)}</span>${lead?.won&&lead.me&&!multi?'<i>我</i>':''}</div>`:''}
      </div>
      <div class="a-record">
        <div class="a-record-heading"><b>本局战绩</b><span>${K.e(summary)}</span></div>
        ${lead?`<div class="a-columns"><span>角色</span><span>战况</span><span>命中</span><span>伤害</span></div>${rows}`:'<div class="a-empty">未记录本局数据</div>'}
      </div>
      <div class="a-result-nav">${s.mode!=='net'?key('M02',K.icon('home',18)+'主菜单','a-small')+key('C01',K.icon('users',18)+'更换角色','a-small'):''}</div>
      <div class="a-next-bout">${ticket(K,'R05','战报','chart','a-report')}${s.mode==='net'?ticket(K,'N01','返回大厅','home','a-red'):ticket(K,'again','再战一局','repeat','a-red')}</div>
    </div>`
  }

  function lobby(s,K) {
    const {rooms,page,total} = K.list(s)
    const input = (name,label,size) => `<input type="text" autocomplete="off" data-field="${name}" aria-label="${label}" placeholder="${label}" maxlength="${size}" value="${K.e(s[name])}" ${name==='code'?'inputmode="numeric"':''}>`
    const rows = rooms.map(room=>{
      const open = room.state==='可加入'
      return key('room:'+room.code,`
        <span class="a-room-title"><b title="${K.e(room.name)}">${K.e(room.name)}</b><small>${room.code}</small></span>
        <span class="a-mode">${K.e(room.mode)}</span>
        <span class="a-occupancy">${K.icon('users',17)}<b>${room.n}</b> / ${room.max}</span>
        <span class="a-join-state">${K.e(room.state)}${K.icon(open?'next':room.state==='已满'?'users':'sword',17)}</span>`,
        'a-room'+(open?' open':''),!open)
    }).join('')
    return `<div class="a-screen a-lobby">
      <div aria-hidden="true" class="a-versus"><i></i><img src="../../assets/sky/menu/cast/naruto.png" alt=""><img src="../../assets/sky/menu/cast/sasuke.png" alt=""></div>
      <div class="a-lobby-top">${back(K,'M02')}<b>联机大厅</b>
        <label class="a-input a-nick">${K.icon('users',18)}昵称 ${input('nick','玩家昵称',14)}</label>
        ${key('server',K.icon('adjust',18)+'服务器','a-small')}
      </div>
      <div class="a-lobby-create">
        <div class="a-create-title"><b>点击模式建房</b><span>混战人数上限</span>
          <div class="a-capacity">${key('limit:-1',K.icon('minus',17),'',s.limit<=2,'减少人数上限')}<b>${s.limit}</b>${key('limit:1',K.icon('plus',17),'',s.limit>=8,'增加人数上限')}</div>
        </div>
        <div class="a-modes">${ticket(K,'host:ffa','自由混战','sword','a-red')}${ticket(K,'host:2v2','2 对 2','users')}</div>
        <div class="a-code"><b>房间码直连</b><label class="a-input">${input('code','6 位房间码',6)}</label>${key('join','加入'+K.icon('next',16),'a-direct')}</div>
      </div>
      <div class="a-lobby-list">
        <div class="a-filters"><label class="a-input">${K.icon('search',19)}${input('query','搜索房间名或房间码',40)}</label>
          ${key('filter',K.e(s.filter)+K.icon('adjust',18),'a-small')}${key('refresh',K.icon('refresh',19)+'刷新','a-small')}
        </div>
        ${rooms.length?`<div class="a-roster">${rows}</div>`:'<div class="a-empty a-no-rooms">暂无可显示的房间</div>'}
        <div class="a-pages">${key('page:-1',K.icon('back',18)+'上一页','a-small',page<=1)}<b>${page} <i>/</i> ${total}</b>${key('page:1','下一页'+K.icon('next',18),'a-small',page>=total)}</div>
      </div>
    </div>`
  }

  function gate(s,K) {
    const lines = K.lines(s)
    const atEnd = s.line >= lines.length
    const line = (lines[s.line] || '').split('\n')
    const text = line.map((t,i)=>t.startsWith('（')?`<small>${K.e(t)}</small>`:t.length===2&&i===line.length-1?`<b>${K.e(t)}</b>`:K.e(t)).join('\n')
    const ornament = `<svg width="49" height="49" viewBox="0 0 48 48" fill="none" stroke="currentColor" stroke-width="1.4" aria-hidden="true">
      <path d="M24 1 44 24 24 47 4 24Z M1 24H8M40 24H47"/>
      <path d="M24 22q-5-4-11-4v12q6 0 11 4 5-4 11-4V18q-6 0-11 4V34M10 22v11q9 1 14 4 5-3 14-4V22"/>
      <path d="m24 7 1 6 5 1-5 1-1 5-1-5-5-1 5-1z" fill="currentColor" stroke="none"/>
    </svg>`
    return `<div class="a-screen a-gate ${atEnd?'enter':'talk'}">
      <div class="a-sanctum"></div>
      ${back(K,'T01')}
      ${atEnd?ticket(K,'enterTower','进入尖塔','tower','a-entry'):`
        ${key('skip','跳过'+K.icon('next',17)+K.icon('next',17),'a-small a-skip')}
        <div class="a-holy-light" aria-hidden="true"></div>
        ${key('advance',`<span class="a-voice"><i></i><span>${ornament}神官 · 梅塔特隆</span><i></i></span>
          <span class="a-tale">${text}</span>
          <span class="a-turn"><span>${lines.map((_,i)=>`<i class="${i===s.line?'on':i<s.line?'done':''}"></i>`).join('')}</span><b>继续${K.icon('next',20)}</b></span>`,'a-dialog')}
      `}
    </div>`
  }

  function forge(s,K) {
    const player = K.forgePlayer(s), choices = K.forgeSkills(s)
    const seat = K.forgeTeam(s)?.some(p=>p.id===player.id&&p.seat!==player.seat)?(player.seat+1)+'席':''
    const skill = choices.find(f=>f.index===s.forge), options = skill?K.forgeOptions(s):[]
    const columns = skill?(options.length===4?3:Math.min(4,options.length+1)):choices.length
    const who = (id,role,name) => `<div class="a-agent"><span>${K.hero(id,146,186)}</span><b><small>${role}</small>${name}</b></div>`
    const skills = () => choices.map(f=>key('forge:'+f.index,`
      <span>${K.art(f.art,48)}</span><b class="${f.name.length>4?'long':''}">${K.e(f.name)}</b>
      <small>${player.id==='mightgai'?K.e(f.desc).replace(/(对一名玩家|[。，])(?=.)/g,'$1<br>'):K.e(f.desc)}</small>
      <i>${f.target?'选择目标':'直接施放'}${K.icon(f.target?'next':'bolt',15)}</i>`,'a-spell')).join('')
    const targets = () => options.map(t=>key('forgeTarget:'+(t.key||t.id),`
      <span>${CAST[t.id]?K.face(t.id,49):K.actor(t.id,49)}</span>
      ${t.key?.startsWith('seat-')?`<em>${t.seat+1}席</em>`:''}
      <b>${K.e(t.name)}</b><small>${t.hp} / ${t.max}</small><i style="--hp:${100*t.hp/t.max}%"></i>`,'a-recipient')).join('')
    const phase = '圣剑锻造 · '+(skill?'选择目标':'选择技能')
    const hint = skill?`<span class="a-chosen">${K.art(skill.art,24)}${seat}${K.e(player.name)} · ${K.e(skill.name)}</span>`:'任选一项免费施放，不占限定次数'
    return `<div class="a-screen a-forge">
      <div inert class="a-field">${K.battle(s,{phase})}</div>
      <div class="a-mask"></div>
      <div class="a-foundry" role="dialog" aria-label="${phase}，剩余 ${s.seconds} 秒">
        <div class="a-pair">${who('caster','决策','卡斯特（我）')}${K.icon('arrow',31)}${who(player.id,seat?'施放 · '+seat:'施放',K.e(player.name))}</div>
        <div class="a-forge-action">
          <div class="a-forge-prompt">${hint}</div>
          <div class="${skill?'a-targets':'a-spells'} cols-${columns}" style="--cols:${columns}">${skill?targets()+key('forgeBack',K.icon('back',17)+'返回选择技能','a-small'):skills()}</div>
        </div>
      </div>
    </div>`
  }

  function assembly(s,K,nav,seats,launch) {
    const {accent,pigment} = K.theme(s)
    return `<div class="a-screen a-assembly" style="--accent:${accent};--pigment:${pigment}">
      ${K.selection(s,true)}
      <div class="a-assembly-nav">${nav}</div>
      <div class="a-dock">${seats}${launch}</div>
    </div>`
  }

  const roomCode = (s,K,action) => key(action,
    `房间码 <b>${K.e(s.roomCode)}</b>${K.icon('copy',17)}`,'a-small a-copy',!s.roomCode,'复制房间码 '+K.e(s.roomCode))

  function room(s,K) {
    const list = K.members(s), count = list.filter(Boolean).length, teams = s.kind==='2v2'
    const mine = list.find(p=>p?.me)
    const nav = `${key('leaveRoom',K.icon('back',18)+'离开','a-small')}
      <b class="a-mode-flag">${teams?'2 对 2':'自由混战'}</b>
      <span class="a-member-count">${K.icon('users',19)}${count} / ${list.length}</span>
      ${roomCode(s,K,'roomCopy')}
      ${s.host&&count<list.length?key('addAI',K.icon('plus',17)+'添加 AI','a-small a-new-ai'):''}
      ${key('N08',K.icon('clock',17)+'时限','a-small')}
      ${key('N09',K.icon('chat',17)+'聊天'+(s.unread?`<i>${s.unread}</i>`:''),'a-small a-chat')}`
    const seat = (p,i) => {
      const badge = teams?(i<2?'甲':'乙'):i+1
      if (!p) return key('seat:'+i,`<i>${badge}</i>${K.icon('users',24)}<small>空席</small>`,'a-guest vacant',true)
      const state = p.disconnected?'重连中':p.ai?'AI':p.host?'房主':(p.me?s.ready:p.ready)?'就绪':'待定'
      const avatar = p.id?K.face(p.id,list.length>4?47:65):K.icon('users',25)
      const title = p.id?CAST[p.id].name:'未选角色'
      const nickname = K.e(p.me?'我':p.nick)
      return key('seat:'+i,`<i>${badge}</i><span>${avatar}</span>
        <strong>${nickname}</strong><small>${title}</small>
        <b>${s.swap===i&&!p.disconnected?'换位':state}</b>`,
        'a-guest'+(p.me?' mine':'')+(s.swap===i?' moving':'')+(state==='待定'?' waiting':p.disconnected?' reconnecting':''),
        false,K.e(p.nick)+' · '+state+' · '+title)
    }
    const seats = `<div class="a-guests ${list.length>4?'compact':''} ${teams?'teams':''}">${list.map(seat).join('')}</div>`
    const label = s.host?'开始对战':s.ready?'取消准备':'准备'
    const status = s.swap>=0?'点另一席交换':!mine?.id?'请先选择角色':!s.host?s.ready?'等待房主开始':'选人后准备':list.some(p=>p?.disconnected)?'等待玩家重连':count<(teams?4:2)?'等待玩家加入':!K.canStart(s)?'等待玩家准备':'全员就绪'
    const launch = key('roomStart',`<b>${label}${K.icon('next',21)}</b><small>${status}</small>`,'a-launch',!K.canStart(s))
    return assembly(s,K,nav,seats,launch)
  }

  function squad(s,K) {
    const list = K.squad(s), count = list.filter(Boolean).length
    const nav = `${back(K,'towerBack')}<b class="a-mode-flag">慈悲尖塔</b>
      ${s.coop?roomCode(s,K,'towerCopy')+key('towerLeave','离开房间','a-small'):`
        ${s.saved?key('towerResume',K.icon('play',16)+'继续第 '+s.saved+' 层','a-small a-resume'):''}
        ${key('towerCreate',K.icon('plus',18)+'创建合作房','a-small a-create-coop')}
        ${key('T04',K.icon('users',18)+'加入房间','a-small')}`}`
    const slot = (p,i) => {
      const active = s.coop?p?.me:s.slot===i
      const allow = !s.coop||s.host
      const adjust = allow&&!p?.me&&(!s.coop||(!p?i===count:p.ai&&i===count-1))
      const swap = allow&&(p||!s.coop&&s.swap>=0)
      const status = !p?'空位':p.me?(s.coop&&s.host?'我 · 房主':'我'):p.ai?'AI':(p.host?'房主 · ':'')+K.e(p.nick)
      const title = p?.id?CAST[p.id].name:p?'未选角色':'空席'
      const body = `<i>${i+1}</i><span>${p?.id?K.face(p.id,63):K.icon('users',24)}</span>
        <b>${title}</b><small>${p?status:!s.coop?'选择站位':'等待加入'}</small>`
      return `<div class="a-slot ${active?'current':''} ${s.swap===i?'moving':''}">
        ${key('slot:'+i,body,'a-slot-hero',s.coop&&!p,'第 '+(i+1)+' 位 '+status+' '+title)}
        ${adjust||swap?`<div>
          ${swap?key('towerSwap:'+i,s.swap===i?'取消':'换位','',false,(s.swap===i?'取消换位':'换位')+' 第 '+(i+1)+' 位'):''}
          ${adjust?key('toggleAI:'+i,p?'移除':K.icon('plus',13)+'AI','',false,(p?'移除':'添加')+' AI 第 '+(i+1)+' 位'):''}
        </div>`:''}
      </div>`
    }
    const hint = s.swap>=0?'已选第 '+(s.swap+1)+' 位，点另一站位的「换位」交换。':s.coop?'房主选角后可开局，未选角的队友将随机分配角色。':'先选站位，再选角色　·　每层自动存档'
    const seats = `<div class="a-squad"><span>${hint}</span><div>${list.map(slot).join('')}</div></div>`
    const waiting = s.coop&&!s.host, picked = list.some(p=>p?.me&&p.id)
    const action = waiting?'等待房主开始':picked?'开始闯关':'请先选择角色'
    const launch = key('towerBegin',`<b>${K.icon('tower',24)}${action}</b><small>共 ${count} 人 ${K.icon('next',15)}</small>`,'a-launch a-ascent',waiting||!picked)
    return assembly(s,K,nav,seats,launch)
  }

  function spire(s,K) {
    const title = K.e(K.guard(s))
    return `<div class="a-screen a-spire ${s.boss2?'eclipse':''}">
      ${K.towerField(s)}
      <div class="a-level">
        <b>${K.icon('tower',24)}第 <strong>${s.floor}</strong> 层</b>
        <small>守层者 ${title}</small>
      </div>
      ${s.gifts.length?key('T11',K.icon('book',18)+'祝福 <b>'+s.gifts.length+'</b>','a-small a-gifts'):''}
    </div>`
  }

  function finale(s,K) {
    const stats = K.towerStats(s)
    const level = s.won?16:s.floor
    const title = s.won?'征服尖塔':'第 '+level+' 层 · 挑战结束'
    const quote = s.won?'你是第一百零七人中，第一个走出来的人。':
      ['塔会记住你怕什么。你越怕，它越往下长。','每个死人都说下次能行。','你欠这塔的次数，还没还清。'][s.deaths%3]
    const floors = Array.from({length:16},(_,i)=>{
      const n = i+1, state = n<level||s.won?'clear':n===level?'fallen':''
      const mark = n===16?'首领':n%4===0?'精英':''
      return `<i class="${state}" style="--n:${n}" aria-label="第 ${n} 层${mark}${state==='clear'?'已通过':state?'挑战结束':'未到达'}">${n}${mark?`<em class="a-corner ${n===16?'boss':''}"></em>`:''}</i>`
    }).join('')
    const champions = stats.map((p,i)=>{
      const [w,h] = [[291,369],[245,312],[190,245]][stats.length-1]
      return `<div class="a-champion ${p.me?'mine':''}" style="--n:${i}">
        <div class="a-arch"></div>
        <div class="a-traveler">${p.id?K.hero(p.id,w,h):K.icon('users',73)}</div>
        <b>${p.me?'<i>我</i>':''}${K.e(p.name)}</b>
      </div>`
    }).join('')
    const body = [['猜拳获胜','wins'],['伤害','damage'],['承伤','taken'],['抵挡','block'],['治疗','heal']]
      .map(([label,field])=>`<div><span>${label}</span>${stats.map(p=>`<b class="${p.me?'mine':''}">${p[field]}</b>`).join('')}</div>`).join('')
    return `<div class="a-screen a-finale ${s.won?'triumph':'defeat'}" style="--party:${stats.length}">
      <div class="a-choir">
        <div class="a-champions">${champions}</div>
        <div class="a-ledger">${body}</div>
      </div>
      <div class="a-chronicle">
        <div class="a-relic">${K.cell('blessing_end',s.won?2:3,2,2,139)}</div>
        <h1>${title}</h1>
        <p>${quote}<small>—— 神官 · 梅塔特隆</small></p>
        <div class="a-climb">
          <div>${K.icon('tower',20)}慈悲尖塔<span>累计阵亡 <b>${s.deaths}</b> 次</span></div>
          <div class="a-milestones">${floors}</div>
          <div class="a-legend"><em class="a-corner"></em>精英层<em class="a-corner boss"></em>首领层</div>
          <span class="a-final-mark">${s.won?K.icon('check',18)+'16 层全部通过':'守层者　'+K.e(K.guard(s))}</span>
        </div>
        <div class="a-retry">${key('M02',K.icon('home',18)+'返回主菜单','a-small')}${ticket(K,'regroup','重新组队','repeat')}</div>
      </div>
    </div>`
  }

  window.VARIANTS.a = (id,s,K) => {
    switch (id) {
      case 'R04': return result(s,K)
      case 'N01': return lobby(s,K)
      case 'T06': return gate(s,K)
      case 'D14': return forge(s,K)
      case 'N04': return room(s,K)
      case 'T01': return squad(s,K)
      case 'T08': return spire(s,K)
      case 'T14': return finale(s,K)
    }
  }
})()
