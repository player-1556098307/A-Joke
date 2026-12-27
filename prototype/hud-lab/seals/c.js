(() => {
  // 同级先看行动限制，再看目标标记。层数、剩余回合和血量均不影响排序。
  const first = {paralyze_turns:5, knockdown_turns:4, skill_disabled_turns:3, ftg_marked_by:2, jiedu_by:1}
  const shield = item => item.field==='shield' || item.field==='holy'
  function order(u) {
    const sorted = [...u.items].sort((a,b) => b.priority-a.priority || (first[b.field]||0)-(first[a.field]||0) || a.index-b.index)
    const slot = sorted.findIndex(shield)
    if (slot>1) sorted.splice(1,0,...sorted.splice(slot,1))
    return sorted
  }

  function render(u) {
    if (!u.items.length) return ''
    const shown = order(u).slice(0,u.visible)
    const hidden = u.items.length-shown.length
    // 护盾常留两位数的空隙，点数变化不挤动相邻印记。
    const tail = hidden ? (shown.length<3 ? 27 : 23) : 0
    const narrow = shown.slice(1).some(shield)
    const slots = shown.map((item,i) => !i ? 30 : shield(item) ? 31 : narrow ? 23 : 27)
    const width = Math.min(u.maxWidth,slots.reduce((a,b)=>a+b,tail))
    const buttons = shown.map((item,i) => {
      const {index,svg,count} = item
      const size = !i ? 'sc-main' : shield(item) ? 'sc-small sc-shield' : 'sc-small'
      const badge = count ? `<b>${count}</b>` : ''
      return `<button type="button" data-i="${index}" class="${size} sc-d${count.length}" style="flex-basis:${slots[i]}px">${svg}${badge}</button>`
    }).join('')
    const more = hidden ? `<button type="button" data-i="more" class="sc-more" style="flex-basis:${tail}px">+${hidden}</button>` : ''
    return `<div class="ribbon sc sc-${u.side}" style="width:${width}px;--sc-tail:${tail}px;--sc-tone:${shown[0].tone};--sc-ink:${u.me?'#142f60':'#10182d'}">${buttons}${more}</div>`
  }

  const css = `
    .ribbon.sc {display:flex;height:24px;isolation:isolate}
    .sc.sc-left {flex-direction:row-reverse}
    .sc::before {
      content:"";position:absolute;z-index:-1;top:-4px;bottom:0;width:calc(100% - var(--sc-tail) + 1px);pointer-events:none;
      background:linear-gradient(112deg,var(--sc-ink) 19px,#253855 20px,#111d33f0 34px,#10182dde);
      clip-path:polygon(0 0,28px 2%,32px 25%,85% 39%,76% 35%,100% 40%,98% 49%,100% 48%,100% 91%,63% 89%,75% 92%,28px 92%,12px 100%,3px 91%,0 66%,2px 68%)
    }
    .sc:not(:has(.sc-more))::before {width:calc(100% + 2px)}
    .sc:not(:has(.sc-small))::before {
      width:100%;
      clip-path:polygon(0 0,100% 0,96% 58%,100% 55%,98% 90%,40% 100%,8% 90%,0 62%,6% 65%)
    }
    .sc.sc-left::before,.sc.sc-left .sc-main::after,.sc.sc-left .sc-more::before {transform:scaleX(-1)}
    .sc button {
      position:relative;display:flex;align-items:flex-start;justify-content:center;
      height:24px;flex-shrink:0;min-width:0;color:#fff5dd;font:700 12.5px/14px Arial,sans-serif
    }
    .sc button>* {pointer-events:none}
    .sc .sc-main::after {
      content:"";position:absolute;inset:19px 0 0;pointer-events:none;background:var(--sc-tone);opacity:.62;
      clip-path:polygon(5% 15%,38% 57%,91% 33%,38% 91%,13% 61%)
    }
    .sc svg {margin-top:1px;width:19px;height:19px;flex:none}
    .sc .sc-main svg {margin-top:-2px;width:23px;height:23px}
    .sc .sc-small:not(.sc-d0) svg,.sc .sc-main.sc-d2 svg {margin-top:2px;width:15.5px;height:15.5px}
    .sc .sc-main.sc-d1 svg {margin-top:0;width:20px;height:20px}
    .sc b {z-index:1;margin-top:7px;font:inherit;letter-spacing:-.25px;text-shadow:0 1px #060c19,1px 0 #10182d,-1px 0 #10182d}
    .sc .sc-small b {color:#f1ebdb}
    .sc .sc-shield:not(.sc-d0) {justify-content:flex-start;padding-left:.5px}
    .sc.sc-left .sc-shield:not(.sc-d0) {padding-left:1.5px}
    .sc .sc-more {
      color:#dfcfac;padding-top:3px;isolation:isolate;
      font:700 11.5px/14px Arial,sans-serif;letter-spacing:-.2px
    }
    .sc .sc-more::before {
      content:"";position:absolute;z-index:-1;inset:2px 0 5px;pointer-events:none;
      background:linear-gradient(133deg,#1d304e 75%,#415371 75%);
      clip-path:polygon(9% 9%,100% 0,94% 70%,73% 93%,4% 100%,11% 57%)
    }
    .sc.sc-right .sc-more {padding-left:2px}
    .sc.sc-right .sc-more::before {left:1px}
    .sc button:is(:hover,:focus-visible,[aria-pressed=true]) {
      box-shadow:inset 0 -2px #ffcf62;background:#ffcf6229
    }
    .sc button:focus-visible {outline:2px solid #ffcf62;outline-offset:0;z-index:1}
    .sc .sc-more:is(:hover,:focus-visible,[aria-pressed=true]) {color:#ffcf62}
    .sc button:is(:hover,:focus-visible,[aria-pressed=true]) svg {filter:brightness(1.2)}
  `
  window.SealDesigns ??= {}
  window.SealDesigns.c = {css,render,order}
})()
