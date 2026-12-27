// Regenerate the two runtime atlases from the reviewed vectors and the actual web brush.
const fs = require('node:fs')
const path = require('node:path')
const db = require('../data/battle_status.json')
global.window = {}
require('../prototype/hud-lab/seals/icons.js')
require('../browser/return_ink.js')

function sheet(name, width, height, groups) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${width*4}" height="${height*4}" viewBox="0 0 ${width} ${height}">\n${groups.join('\n')}\n</svg>\n`
  fs.writeFileSync(path.resolve(__dirname, '../assets/sky/court', name + '.svg'), svg)
}
function group(id, transform, svg) {
  // Separate stroke and face explicitly for SVG importers that ignore paint-order.
  const paths = svg.match(/<path[^>]*\/>/g).map(p => p.replace(/\s+/g, ' ')).flatMap(p => {
    if (!p.includes('paint-order')) return [p]
    return [p.replace(/fill="[^"]*"/,'fill="none"').replace(' paint-order="stroke fill"',''),
            p.replace(/ stroke=.*? paint-order="stroke fill"/,'')]
  })
  return `  <g id="${id}" transform="${transform}">\n    ${paths.join('\n    ')}\n  </g>`
}
const entries = [...db.items, {...db.singleShield,field:'holy'}].sort((a,b) => a.icon - b.icon)
sheet('return_sigils', 32*db.columns, 32*db.rows, entries.map(({field, icon}) =>
  group(field, `translate(${icon%db.columns*32} ${Math.floor(icon/db.columns)*32})`, window.SealArt[field])))

const stamp = {svg:'',priority:2,count:'1',index:0}
sheet('sole_brush', 108, 132, ['others','self','solo-others','solo-self'].map((id,i)=>{
  const solo = i >= 2
  const items = Array(solo?1:4).fill(stamp)
  const html = window.SealDesigns.a.render({items,me:i%2,visible:solo?1:3,maxWidth:108})
  return group(id, `translate(0 ${33*i+5})`, html)
}))
