(() => {
  const text = value => String(value).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')

  function label(name,energy,badge,width){
    const tag=badge==='友'?'ally':badge==='敌'?'foe':badge.length===2?'seat':badge.length>2?'seat local':''
    const left=[14,36,38,46][badge.length]
    // 预留闪电和实际气量的宽度。只在最长一行放不下时缩小姓名字号。
    const room=width-left-30,digits=String(energy).length
    const compact=room-digits*9.2<name.length*13
    const size=Math.min(width<170?15:16,Math.floor((room-digits*(compact?7.3:9.2))*2/name.length)/2)
    return `${badge?'<em class="'+tag+'">'+text(badge)+'</em>':''}<strong style="left:${left}px;font-size:${size}px">${text(name)}</strong><b class="qi${compact?' compact':''}">${Number(energy)}</b>`
  }

  function meter(hp,max,width,scale=1){
    hp=Number(hp)
    max=Number(max)
    const ratio=Math.max(0,Math.min(100,100*hp/max))
    // 同一上限固定槽长，避免 15.75 降到 15.5 时色条反而变长。
    const reserve=max<100?54:62
    const track=(width?width-30-reserve:145)*scale
    const unit=track/max<4?5:1
    const step=100*unit/max
    const tick=track*unit/max<5?3:4
    const digits=String(hp).length+Number(!width&&max>=100)
    const size=digits>5?'long':digits>4?'tight':digits>3?'compact':''
    return `<i class="meter${ratio<=25?' low':''}${ratio===0?' empty':''}" style="--hp:${ratio}%;--step:${step}%;--major:${step*4}%;--tick:${tick}px"></i><span aria-label="${hp}/${max}" class="${size}" style="--reserve:${reserve}px">${hp}<small><i>/</i>${max}</small></span>`
  }

  window.InkHealth={label,meter}
})()
