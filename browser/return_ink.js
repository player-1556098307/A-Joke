(() => {
  // One horizontal brush under the soles. Its top edge follows the ground shadow.
  function sweep(me, solo) {
    const ink = me ? '#142f60' : '#10182d'
    const wash = me ? '#4273ae' : '#354960'
    const rim = me ? '#ffca59' : '#496079'
    if(solo) return `<svg class="ar-ink ar-solo" aria-hidden="true" viewBox="0 -5 34 33" preserveAspectRatio="none">
      <path fill="#080f21" d="M1 6 Q8 -1 21 0 L17 -1 Q25 -1 33 5 L30 5 34 10 32 10 Q34 20 25 23 L29 22 Q18 28 5 23 L8 22 Q2 20 1 13 L0 15 2 8 0 10Z"/>
      <path fill="${ink}" d="M2 8 Q10 -1 22 2 L19 1 Q30 0 32 9 L31 8 Q34 21 21 22 L25 22 Q11 26 3 18 L5 18 2 14Z"/>
      <path fill="${wash}" d="M2 5 Q14 -3 31 4 L21 3 25 5 Q14 2 5 8 L8 5Z"/>
      <path fill="${rim}" d="M5 21 Q15 25 30 20 L23 23 25 23 Q14 26 5 21Z"/>
    </svg>`
    return `<svg class="ar-ink" aria-hidden="true" viewBox="0 -5 108 33" preserveAspectRatio="none">
      <path fill="#070f21" d="M1 7 13 4 5 4 Q18 0 47 0 L36 -1 75 0 69 -1 Q94 0 108 4 L102 5 107 8 104 9 108 14 104 14 107 19 98 20 104 21 Q85 25 62 24 L68 25 Q34 26 14 22 L20 24 3 20 6 19 0 16 4 15 1 13 3 10 0 10Z"/>
      <path fill="${ink}" d="M1 8 Q15 2 45 2 L36 1 75 1 72 2 105 5 101 6 106 12 104 12 105 18 Q94 22 76 22 L82 23 Q35 26 6 19 L10 19 1 15 4 13Z"/>
      <path fill="${wash}" d="M5 6 Q23 -1 62 1 L47 3 50 2 Q23 3 9 7 L16 4ZM66 1 Q90 0 108 5 L97 5 100 6Z M0 12 6 11 1 13Z"/>
      <path fill="${rim}" d="M7 20 Q44 26 92 21 L86 23 99 21 Q81 25 47 24 L56 25 Q22 24 7 20Z"/>
      <path fill="${ink}" d="M0 5 11 2 7 4ZM96 2 105 1 100 3ZM99 23 107 20 104 22ZM2 22 21 25 8 24Z"/>
    </svg>`
  }

  function render(u) {
    if (!u.items.length) return ''
    const shown = (u.arranged||u.items).slice(0, u.visible)
    const hidden = u.items.length - shown.length
    const sizes = shown.map(({count}) => count ? 24 + count.length * 5 : 26)
    if (hidden) sizes.push(hidden > 9 ? 36 : 27)
    else if (shown.at(-1).count) sizes[sizes.length - 1] += 4
    const solo = sizes.length === 1
    const w = Math.min(u.maxWidth, solo ? 34 : sizes.reduce((a,b) => a+b), 108)
    const buttons = shown.map(({index,svg,priority,count,tone}, i) =>
      `<button type="button" data-i="${index}" style="flex-basis:${sizes[i]}px;--ar-tone:${tone};--ar-size:${priority === 1 ? 19 : 21}px">
        ${svg}${count ? `<b data-digits="${count.length}">${count}</b>` : ''}
      </button>`)
    if (hidden) buttons.push(`<button type="button" data-i="more" style="flex-basis:${sizes.at(-1)}px"><span>+${hidden}</span></button>`)
    return `<div class="ribbon ar-return" style="width:${w}px${u.night?';--ar-fold:#a39375':''}">${sweep(u.me,solo)}${buttons.join('')}</div>`
  }

  const css = `
    .ar-return {height:24px;display:flex;isolation:isolate;--ar-tone:#ffcf62}
    .ar-return .ar-ink {position:absolute;top:-5px;left:-4px;width:calc(100% + 8px);height:33px;pointer-events:none;z-index:-1}
    .ar-return .ar-solo {left:-2px;width:calc(100% + 4px)}
    .ar-return button {
      position:relative;flex:1 1 auto;min-width:23px;height:24px;display:flex;align-items:center;justify-content:center;
      color:var(--ar-tone);font:900 13px/1 Arial,sans-serif;letter-spacing:0
    }
    .ar-return button svg {width:var(--ar-size);height:var(--ar-size);pointer-events:none;min-width:15.5px}
    .ar-return button:has(b) svg {width:calc(var(--ar-size) - 2px);height:19px;margin-top:-3px}
    .ar-return button:has(b):not(:last-child) {padding-right:2px}
    .ar-return button:has(b[data-digits="2"]):not(:last-child) {padding-right:1px}
    .ar-return button b {flex:none;margin-top:8px;color:#fff5dd;font:700 13px/1 Arial,sans-serif;letter-spacing:-.36px;-webkit-text-stroke:2px #080f21;paint-order:stroke fill}
    .ar-return button b[data-digits="2"] {font:700 12px/1 Arial,sans-serif;letter-spacing:-.6px}
    .ar-return button:has(b):last-child:not(:only-of-type) {padding-right:7px}
    .ar-return button:last-child b {margin-top:5px}
    .ar-return [data-i=more] {flex-shrink:.35;padding-left:2px}
    .ar-return [data-i=more] span {
      display:grid;place-items:center;width:calc(100% - 2px);height:17px;margin-top:-5px;
      color:#10182d;background:var(--ar-fold,#e1c893);font-size:11.5px;letter-spacing:-.3px;
      clip-path:polygon(3px 2px,100% 0,calc(100% - 1px) 55%,calc(100% - 5px) 95%,0 100%,2px 56%,0 63%)
    }
    .ar-return button:is(:hover,:focus-visible,[aria-pressed=true])::before {
      content:'';position:absolute;inset:0 0 1px;z-index:-1;background:var(--ar-tone);opacity:.22;
      clip-path:polygon(14% 5%,100% 0,89% 90%,0 100%)
    }
    .ar-return button:is(:hover,:focus-visible,[aria-pressed=true])::after {
      content:'';position:absolute;inset:auto 0 0;height:4px;background:var(--ar-tone);
      clip-path:polygon(2% 25%,100% 0,75% 54%,88% 54%,0 100%)
    }
    .ar-return button:focus-visible {outline:1px solid #fff5dd;outline-offset:-1px}
  `
  window.SealDesigns ??= {}
  window.SealDesigns.a = {css, render}
})()
