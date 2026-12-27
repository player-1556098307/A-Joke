// Each seal is drawn at 32 units. Keep the cut, highlight and shadow broad enough for 16 px.
(() => {
  const ink = '#0c182c'
  const paints = {
    gold: ['#ffcb55','#c76b25','#fff3b3'],
    iris: ['#c6afff','#8157bf','#fff3ff'],
    red:  ['#ff6851','#b52d43','#ffe3ad'],
    jade: ['#63e8cb','#218d9d','#e0fff3'],
    frost:['#d7e7f5','#738fae','#fffcde']
  }
  const art = {}
  // Body, turned plane, reflected light, ink cut and optional accent.
  function seal(key,paint,body,side,light,cut='',accent='',accentColor='#fff8db') {
    const [base,shade,shine]=paints[paint]
    const path=(d,c)=>d?`<path d="${d}" fill="${c}"/>`:''
    const shape=`<path d="${body}" fill="${base}" stroke="${ink}" stroke-width="3.5" stroke-linejoin="round" paint-order="stroke fill" fill-rule="evenodd"/>`
    art[key]=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" aria-hidden="true">${shape}${path(side,shade)}${path(light,shine)}${path(cut,ink)}${path(accent,accentColor)}</svg>`
  }

  // Mark: upright three-edged spear and two open swirls. No handle or inventory ring.
  seal('ftg_marked_by','gold',
    'M16 1.7 20 12 18.3 16 23 12 25 5Q33 13 26 22L20 26 22 20 18 22 19 27 16 30 13 27 14 22 10 20 12 26 6 22Q-1 13 7 5L9 12 13.7 16 12 12Z',
    'M16 2V21L20 12ZM4 13Q6 20 11 21L12 26Q4 21 4 13ZM27 10Q30 19 20 26L22 20Z',
    'M16 2V18L12 12ZM7 5 9 12 14 17Q8 15 6 11L4 14ZM25 5 22 14 18 16 23 11Z',
    'M6 14 14 20 10 19ZM26 14 18 20 22 19Z','M16 21 18.7 26 16 29 13.3 26Z','#ffedd5')

  // 解: folded book and a four-tipped reader's spark.
  seal('jiedu_by','iris',
    'M2 8 12 11 16 14 20 11 30 8 29 24 20 26 16 30 11 26 3 24ZM16 2 18 6 23 7 18 9 16 13 14 9 9 7 14 6Z',
    'M16 16 30 8 28 23 19 26 16 30ZM3 18 13 23 15 27 4 23Z',
    'M2 8 13 12 16 16 5 13ZM17 16 21 12 30 8 28 13ZM16 2 18 6 23 7 18 9 16 13 14 9 9 7 14 6Z',
    'M14.5 15 17.5 15 16 29 14.5 24ZM6 15 12 17 12 20 6 18Z','M20 18 26 15 26 18 20 21Z')

  // Solar wheel, with a single spear of light through its centre.
  seal('invincible_turns','gold',
    'M16 2 20 7 25 5 25 11 30 16 25 20 26 26 19 25 16 30 12 25 6 26 7 20 2 16 7 12 6 6 12 7Z',
    'M2 16H30L25 20 26 26 19 25 16 30 12 25 6 26 7 20Z',
    'M16 2 20 7 25 5 21 11 16 9 9 12 6 6 12 7Z',
    'M16 6 19 12 26 16 19 19 16 26 13 19 6 16 13 12Z','M16 10 18 14 22 16 18 17 16 22 14 17 10 16 14 14Z')

  // Fox mask with carved eyes.
  seal('nine_tails_invincible','gold',
    'M2 3 13 9 16 6 20 9 30 3 27 17 29 21 21 25 16 30 11 25 3 21 5 17Z',
    'M2 3 11 12 6 16ZM30 3 22 11 26 16ZM16 7 20 9 22 23 16 29Z',
    'M4 8 12 13 14 17 6 15ZM28 8 20 13 18 17 26 15ZM6 20 13 22 16 28Z',
    'M6 15 13 17 14 21 9 19ZM26 15 19 17 18 21 23 19ZM13 23H19L16 26Z',
    'M16 9 19 13 16 17 13 13Z','#e84438')

  // Two curved swords. The top blade is turned into the light.
  seal('counter_stance','red',
    'M2 3Q12 5 18 14L22 18 26 15 28 18 25 21 30 26 26 30 21 25 18 28 15 26 18 22 6 11Z M30 3 26 11 18 18 14 22 17 26 14 28 11 25 6 30 2 26 7 21 4 18 6 15 10 18 14 14Q20 6 30 3Z',
    'M3 26 9 20 13 23 6 29ZM29 26 23 20 19 23 26 29ZM12 18 22 8 26 11 15 22Z',
    'M2 3 9 5 22 19 19 22 6 10ZM30 3 24 6 16 14 19 16Z',
    'M9 13 12 14 19 21 18 23ZM14 9 20 12 24 17 22 18Z',
    'M5 17 7 15 16 24 14 26ZM16 24 25 15 27 17 18 26Z','#ffd571')

  // A revolving red iris enclosed by a tapered brush stroke.
  seal('uchiha_stance','red',
    'M2 17Q6 5 18 5L15 2Q27 5 29 13L25 11 30 17Q25 27 14 27L17 30Q6 28 3 22L8 23Z',
    'M3 17Q16 26 30 17 25 27 14 27L17 30Q7 28 3 22L8 23Z',
    'M3 15Q9 5 19 7L24 11Q13 8 3 15Z',
    'M4 17Q14 5 28 16 16 27 4 17Z',
    'M16 10A6 6 0 1 1 15.99 10M16 14A2.5 2.5 0 1 0 16.01 14','#ff6553')

  // Jade kite shield.
  seal('shield','jade',
    'M16 2 29 7 27 19Q24 26 16 30 7 25 5 19L3 7Z',
    'M16 3 29 7 27 19 21 26 16 30Z',
    'M16 2 29 7 26 10 16 7 7 10 6 17 3 7Z',
    'M16 7 25 10 23 18 16 25 9 18 7 10 14 12 16 19Z',
    'M16 7V24L22 18 24 11Z','#a7fff0')

  // The single-use shield is a winged facet. Keep it different from invincibility.
  seal('holy','gold',
    'M2 6Q9 9 16 2 23 9 30 6L27 15 30 12Q30 19 24 21L26 22 16 30 6 22 8 21Q2 19 2 12L5 15Z',
    'M16 3 24 8 30 6 24 19 26 22 16 30ZM5 17 15 25 16 30Z',
    'M2 6 12 10 7 14ZM16 3 23 8 16 10 9 8ZM30 6 25 13 20 11Z',
    'M16 7 23 14 16 26 9 14Z',
    'M16 10 18 14 23 15 18 17 16 22 14 17 9 15 14 14Z')

  // One bright facet protected by two folded wings.
  seal('immune_next_attack','jade',
    'M2 6 9 9 12 25 4 20 8 20 3 15ZM30 6 23 9 20 25 28 20 24 20 29 15ZM16 2 22 13 16 30 10 13Z',
    'M2 9 8 15 12 25 4 20 8 20 3 15ZM16 2 22 13 16 30Z',
    'M2 6 9 9 10 14ZM30 6 23 9 22 14ZM16 2 16 21 10 13Z',
    'M16 8 20 13 16 21 13 13Z','M16 11 18 14 16 17 15 14Z','#fff4c4')

  // A broken red ring and two converging discharges read separately from the gold energy bolt.
  seal('paralyze_turns','red',
    'M4 6 10 8 16 3 17 7 25 3 24 10 30 13 26 17 29 24 21 23 16 30 13 25 5 28 7 20 2 17 6 14Z',
    'M2 17 16 17 26 11 25 17 29 24 21 23 16 30 13 25 5 28 7 20Z',
    'M4 6 10 8 16 3 12 11 8 14ZM25 4 23 12 20 12ZM24 20 29 24 22 23 16 30Z',
    'M10 9 14 12 21 6 19 13 26 15 13 26 14 19 6 17Z',
    'M22 3 17 14 23 15 11 28 15 18 9 17Z')

  // Upward impact plume. Tall outer silhouette without a lightning glyph.
  seal('knockdown_turns','red',
    'M16 2 28 13 21 11 24 20 18 14 16 30 12 15 6 21 10 11 3 14ZM3 23 10 20 7 28ZM29 20 26 28 22 21Z',
    'M16 3V29L18 14 24 20 21 11 28 13ZM3 23 9 20 7 28Z',
    'M16 2 16 7 7 12ZM16 10 15 24 12 15ZM29 20 26 26 22 21Z')

  // Folded paper seal, with a broad painted X.
  seal('skill_disabled_turns','red',
    'M4 5 23 2 29 8 24 30 16 27 11 30 5 25 9 10 2 12Z',
    'M23 2 29 8 24 30 18 25 24 10 19 10ZM5 25 14 23 11 30Z',
    'M4 5 23 2 19 7 5 10ZM6 24 10 9 13 9 9 24Z',
    'M10 10 14 9 18 13 22 9 25 12 21 16 24 21 20 24 17 20 12 25 9 21 14 16Z')

  seal('untargetable_turns','frost',
    'M2 16Q12 3 23 9L19 12Q11 10 7 16L10 19 7 22ZM30 16Q20 29 9 23L13 20Q21 22 25 16L22 13 25 10ZM15 11Q21 11 21 16 21 21 16 21 11 21 11 16 11 11 15 11Z',
    'M3 16 7 20 10 19 7 22ZM14 20Q23 21 30 16 21 27 11 23Z',
    'M3 16Q13 4 23 9L19 12Q12 9 3 16Z',
    'M1 26 25 1 31 6 7 31Z','M3 27 26 3 29 5 7 29Z','#ff906e')

  // Hourglass inside a pair of tapering strokes.
  seal('delayed_damages','red',
    'M6 3H29L26 8H23Q24 13 19 16 24 19 23 24H27L24 29H2L5 24H9Q8 19 13 16 8 13 9 8H4Z',
    'M19 5 24 5 23 12 19 16 23 20 23 25 27 24 24 29H8L13 25Z',
    'M6 3H29L24 6H5ZM6 24H22L17 27H4Z',
    'M11 8H21Q20 13 16 15 12 13 11 8ZM11 24Q13 18 16 17 19 18 21 24Z',
    'M12 10H20L16 14ZM12 24 16 20 20 24Z','#ffcd63')

  seal('clone_count','jade',
    'M2 9 10 3 22 5 19 9 6 14 7 20 3 17ZM9 14 17 8 30 10 28 22 18 29 10 24Z',
    'M2 9 10 3 22 5 17 9 8 13 3 17ZM18 10 30 10 28 22 18 29Z',
    'M9 14 17 8 30 10 19 14 13 18ZM11 22 17 25 18 29 10 24Z',
    'M12 17 18 19 18 22 13 21ZM26 14 25 19 20 21 20 18Z')

  seal('night_curtain_active','iris',
    'M17 2C-4 6 -1 31 18 30Q27 29 30 19C15 27 6 11 17 2ZM23 3 25 9 30 11 25 13 23 18 21 13 16 11 21 9Z',
    'M3 13Q9 30 27 21L30 19C27 33 3 35 3 13Z',
    'M17 2Q5 7 8 18L4 15 5 10Q9 3 17 2ZM23 3 25 9 30 11 25 13 23 18 21 13 16 11 21 9Z')

  seal('damage_double_next','gold',
    'M3 3 13 7 21 16 9 27 2 30 10 16ZM16 3 25 7 30 15 23 25 13 30 23 16Z',
    'M2 30 11 16H21L9 27ZM14 30 23 16H30L23 25Z',
    'M3 3 13 7 21 16 12 12ZM16 3 25 7 30 15 24 11Z')

  seal('burning','red',
    'M11 30Q-2 25 5 11L9 17Q8 6 19 2 16 10 23 13L26 8Q35 23 21 30C15 32 14 30 11 30Z',
    'M5 11Q4 23 12 23L17 30Q0 30 5 11ZM20 12 26 16 26 9Q34 24 20 30L17 23Z',
    'M18 3Q11 10 15 16L10 14Q10 7 18 3ZM5 11 9 17 7 20Z',
    'M11 29Q6 24 11 19L14 21 17 14Q26 22 21 29L16 31Z',
    'M11 26Q10 23 13 21L15 24 18 18Q24 27 16 30Z','#ffcf55')

  seal('bell_count','gold',
    'M12 7V3L17 2 20 4 19 7Q26 9 26 18L30 22 28 25H4L2 22 6 18Q6 10 12 7ZM12 27H20Q17 33 12 27Z',
    'M17 7Q24 8 26 18L30 22 27 25H9L12 21 20 20Z',
    'M8 17Q8 10 15 9L12 17ZM6 20 25 19 28 22H5Z',
    'M8 17H24L24 19 6 20Z','M16 10 19 13 16 17 14 14Z','#9c4c33')

  seal('gate_count','jade',
    'M2 3Q16 7 30 3L28 10H24V14H27V17H24L26 29H20L19 17H13L12 29H6L8 17H5V14H8V10H4ZM13 10V14H19V10Z',
    'M5 8H28L26 11H23L25 29H20L19 17 16 14H20V10H9L10 25 6 29 8 10H5Z',
    'M2 3Q16 7 30 3L27 7Q13 10 4 7ZM8 10 11 10 9 22 7 23ZM5 14H27L26 16H6Z',
    'M14 10H18V14H14Z','M16 18 19 23 16 28 13 23Z','#ffc963')

  // Feather cut through with a long sweeping slit.
  seal('phantom_count','jade',
    'M2 29 8 20 9 10 14 5 13 11Q20 3 30 2L26 12 20 14 25 15 19 21 12 22Z',
    'M3 29 29 3 26 12 20 14 25 15 19 21 12 22Z',
    'M29 2Q15 8 10 19L14 11ZM9 10 14 5 11 17Z',
    'M5 28Q12 16 25 8L13 20Z','M19 23 24 22 21 27Z','#94fff1')
  // A tail coiled clockwise around a vermilion core.
  seal('nine_tails_stage','gold',
    'M3 12Q6 4 16 3L11 7 24 2 21 7 28 6 25 10Q36 22 20 29C5 34 0 21 6 14L2 19Z',
    'M3 12 13 8Q4 16 9 24 15 30 26 24 18 34 8 28 3 24 6 14L2 19ZM21 8 28 6 25 10 29 16Z',
    'M3 12Q6 4 16 3L11 7 24 2 21 7 16 6Q6 9 3 16ZM24 11Q33 19 22 25 27 19 24 11Z',
    'M21 23Q13 30 9 21C6 13 17 7 22 15Q24 19 19 20L15 18Q14 24 21 23Z',
    'M14 11Q22 8 25 15C29 24 15 28 13 19Q16 23 20 20 23 16 14 11Z','#ff7252')

  // Four paper wards stand at the corners of a containment field.
  seal('binding_field_turns','iris',
    'M4 8 16 2 28 8 29 22 16 30 3 22ZM8 11 7 20 16 25 25 20 24 11 16 7Z',
    'M16 2 28 8 24 11 16 7ZM3 22 7 20 16 25 25 20 29 22 16 30Z',
    'M4 8 16 2 10 9 7 16ZM24 11 28 8 29 22 25 20Z',
    'M10 17 16 9 22 17 16 23Z','M10 16 15 14 16 9 18 14 22 16 18 18 16 23 14 18Z','#ead8ff')

  seal('projected_skill','jade',
    'M29 2 26 12 16 21 18 25 14 26 11 23 6 30 2 26 9 20 5 17 7 13 11 16 21 5ZM4 12 6 6 11 4 14 6 9 8 7 13ZM20 27 24 23 29 20 28 25 24 29Z',
    'M29 2 26 12 16 21 12 19ZM2 26 10 20 11 23 6 30Z',
    'M29 2 12 19 11 16 21 5ZM4 12 6 6 12 4 7 9ZM21 26 29 20 26 25Z',
    'M9 15 18 23 16 25 6 17Z','M6 15 10 16 17 23 15 23Z','#ffcf62')

  seal('immortal_medal','gold',
    'M4 2H12L16 7 20 2H28L23 11 28 16 26 25 16 30 6 25 4 16 9 11Z',
    'M4 2H12L16 7 20 2H28L22 12H10ZM6 18 16 27 27 19 26 25 16 30 6 25Z',
    'M4 16 10 10 20 10 9 15 6 21ZM20 2H25L19 8Z',
    'M8 18 12 13 20 13 24 18 22 23 16 26 10 23Z',
    'M11 17 14 15 16 17 19 15 22 17 21 20 16 24 12 20Z','#ffa765')

  // Phoenix in a single rising gesture.
  seal('niepan_active','red',
    'M2 4 10 9 14 15 16 8 22 4 29 7 23 10 20 17 30 12 27 19 17 25 10 30 12 23 6 26 10 19 4 17Z',
    'M3 10 14 17 19 14 17 21 29 15 26 20 17 25 10 30 12 23 6 26 10 19 4 17Z',
    'M2 4 10 9 14 15 6 10 7 13 3 11ZM16 8 22 4 29 7 21 7 16 12ZM20 17 30 12 27 16Z',
    'M20 8 24 7 22 10ZM10 18 14 18 14 20Z','M13 23 23 13 20 18 23 18Z','#ffce53')

  // Plated pauldrons and a broad lamellar chest.
  seal('bati_active','jade',
    'M2 11 7 5 12 7 16 11 20 7 25 5 30 11 28 19 24 16 25 26 16 29 7 26 8 16 4 19Z',
    'M16 11 24 9 29 13 28 19 24 16 25 26 16 29ZM7 22 16 24V29L7 26Z',
    'M2 11 7 5 12 7 15 12 8 9 3 13ZM30 11 25 9 17 12 20 7 25 5Z',
    'M8 12 16 16 24 12 20 20 16 23 12 20ZM7 21 15 24 12 26 7 24ZM25 21 17 24 20 26 25 24Z',
    'M16 13 19 17 16 21 13 17Z')

  seal('glory_charge','gold',
    'M2 10 8 5 16 3 24 5 30 10 21 22 17 22 19 28 16 30 13 28 15 22 11 22Z',
    'M2 10 12 12 16 22H11ZM30 10 20 13 16 22H21ZM16 22 19 28 16 30Z',
    'M2 10 8 5 16 3 24 5 30 10 22 8 16 7 11 8Z',
    'M7 17 13 16 15 22 10 19ZM25 17 20 20 17 22 19 16ZM8 6 14 13 11 14ZM24 6 21 14 18 13Z',
    'M16 7 20 12 16 19 12 12Z','#f05a37')

  seal('berserker','red',
    'M3 2 10 10 16 7 22 10 29 2 29 14 26 19 28 26 20 23 16 30 12 23 4 26 6 19 3 14Z',
    'M16 8 22 10 27 6 25 19 28 26 20 23 16 30ZM6 19 12 21 4 26Z',
    'M3 2 12 13 6 11 6 15 3 12ZM29 2 29 10 22 13ZM16 7 21 10 16 13 11 10Z',
    'M6 14 15 17 14 23 11 20ZM26 14 17 17 18 23 21 20ZM14 25 16 22 18 25 16 28Z',
    'M7 15 13 17 12 19ZM25 15 19 17 20 19Z','#ffd473')

  seal('stomp_active','red',
    'M13 2 24 4 21 13 25 21H4L5 15 12 12ZM2 23 12 25 16 30 21 26 30 23 23 30 11 30ZM27 13 30 15 27 20Z',
    'M18 4H24L21 13 25 21H4L7 18 17 16ZM9 26 16 28 23 26 21 30H13Z',
    'M13 2 24 4 21 7 12 6ZM5 15 12 12 14 15 6 17ZM2 23 11 25 13 28ZM27 13 30 15 27 20Z',
    'M13 9 22 10 21 13 12 12Z','M13 22 16 24 20 22 16 29Z','#ffde75')

  // A rising knot of three claw marks.
  seal('fury_marks','red',
    'M2 23 5 13 13 5 11 13 5 21ZM7 27 12 14 23 2 19 13 12 24ZM14 30 23 15 30 10 25 23Z',
    'M2 23 6 15 11 13ZM7 27 14 16 19 13 12 24ZM14 30 23 19 28 16 25 23Z',
    'M5 13 13 5 10 11ZM12 14 23 2 18 11ZM23 15 30 10 24 19Z')
  window.SealArt=art
})()
