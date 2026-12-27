(() => {
  function render(u) {
    if (!u.items.length) return ''
    const shown = (u.arranged || u.items).slice(0, u.visible)
    const extra = u.items.length - shown.length
    const compact = extra > 0 && shown.length === 3
    const pageWidth = extra > 9 ? 32 : 26
    let span = extra ? pageWidth : 0
    const stamps = shown.map(({index, svg, count, tone, priority}) => {
      const reserve = 3 + count.length * (compact ? 6.5 : 7)
      const slot = 23 + count.length * 7
      span += slot
      const size = (count ? 16 : 17.5) + priority
      const numeral = count ? `<b>${count}</b>` : ''
      return `<button type="button" data-i="${index}" style="width:${slot}px;--sb-tone:${tone};--sb-size:${size}px;--sb-reserve:${reserve}px">${svg}${numeral}</button>`
    })
    if (extra) stamps.push(`<button type="button" data-i="more" class="sb-more" style="width:${pageWidth}px">
      <svg viewBox="0 0 26 20" preserveAspectRatio="none" aria-hidden="true">
        <path fill="#0b1529" d="M2 2L26 0L24 15L18 20L0 20Z"/>
        <path fill="#293d5b" d="M3 3L24.5 1.6L23 14.5L17.5 18.5L1.5 18.5Z"/>
        <path fill="#ceae78" d="M17.5 18.5L18 14.3L23 14.5Z"/>
      </svg><span>+${extra}</span></button>`)
    const width = Math.min(span, Math.max(23 * stamps.length, u.maxWidth - 4))
    return `<div class="ribbon sb-ink sb-${u.side}" style="width:${width}px;--sb-ink:${u.me ? '#142f60' : '#10182d'};--sb-font:${compact ? 12 : 13}px">
      <svg class="sb-edge" viewBox="0 0 100 9" preserveAspectRatio="none" aria-hidden="true">
        <path fill="var(--sb-ink)" d="M0 5Q30 2 95 0L89 1L100 1Q99 5 94 9L88 6Q55 4 7 8L19 6L1 8Z"/>
        <path fill="#fff5dd2b" d="M1 6L51 3L14 6ZM75 1L95 1L82 2Z"/>
      </svg>${stamps.length > 1 ? `<svg class="sb-sill" viewBox="0 0 100 9" preserveAspectRatio="none" aria-hidden="true">
        <path fill="var(--sb-ink)" d="M0 0Q7 6 26 5L20 6Q49 7 100 1L94 4L97 4Q62 8 26 7L32 6Q7 9 0 0Z"/>
      </svg>` : ''}${stamps.join('')}</div>`
  }

  const css = `
    .sb-ink {display:flex;height:25px;isolation:isolate;filter:drop-shadow(0 1px .5px #07102396)}
    .sb-edge {position:absolute;top:-4px;width:100%;height:14px;pointer-events:none}
    .sb-sill {position:absolute;top:15px;width:100%;height:9px;pointer-events:none}
    .sb-right :is(.sb-edge,.sb-sill) {transform:scaleX(-1)}
    .sb-ink button {
      position:relative;min-width:23px;height:100%;color:var(--sb-tone);
      font:700 var(--sb-font)/14px Arial,sans-serif;letter-spacing:0
    }
    .sb-ink button:not(.sb-more)::before {
      content:"";position:absolute;inset:1px 0 4px;background:var(--sb-ink);
      clip-path:polygon(8% 13%,100% 3%,89% 53%,95% 48%,76% 67%,30% 75%,54% 67%,8% 65%,3% 32%)
    }
    .sb-ink button:not(.sb-more):has(b)::before {
      clip-path:polygon(8% 12%,76% 6%,74% 12%,100% 22%,100% 71%,98% 95%,82% 100%,40% 95%,56% 90%,36% 71%,55% 73%,10% 59%)
    }
    .sb-ink button>svg {
      position:absolute;top:0;left:calc(50% - var(--sb-size)/2);
      width:var(--sb-size);height:auto
    }
    .sb-ink button:has(b)>svg {
      top:1px;left:.25px;width:min(18.5px,var(--sb-size),100% - var(--sb-reserve))
    }
    .sb-ink b {
      position:absolute;right:clamp(2px,100% - var(--sb-reserve) - 16.5px,3.5px);
      top:6px;color:#fff5dd;font:inherit
    }
    .sb-ink .sb-more {--sb-tone:#ffcf62;color:#e7c989}
    .sb-ink .sb-more svg {top:-1px;left:3px;width:calc(100% - 3px);height:19px}
    .sb-more span {position:absolute;inset:1.5px 0 auto 2px;font:700 11.5px/12px Arial,sans-serif}
    .sb-ink button:is(:hover,:focus-visible,[aria-pressed=true])::after {
      content:"";position:absolute;left:1px;right:2px;bottom:0;height:4px;
      clip-path:polygon(0 78%,26% 19%,18% 44%,100% 0,89% 78%,12% 100%);
      background:linear-gradient(var(--sb-accent,var(--sb-tone)) 63%,#10182d 63%)
    }
    .sb-ink button:focus-visible {outline:2px solid #ffcf62;outline-offset:0}
    .sb-ink button[aria-pressed=true] {--sb-accent:#ffcf62}
  `
  window.SealDesigns.b = {css, render}
})()
