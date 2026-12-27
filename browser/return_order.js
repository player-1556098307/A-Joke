// Only the HUD display order changes. Input indices stay in catalog order.
window.SealRules=(()=>{
  const control=['paralyze_turns','knockdown_turns','skill_disabled_turns']
  function priority(field) {
    if(control.includes(field)||field==='ftg_marked_by'||field==='jiedu_by')return 3
    if(['invincible_turns','nine_tails_invincible','shield','holy','immune_next_attack','counter_stance','uchiha_stance','untargetable_turns','delayed_damages','niepan_active','burning','immortal_medal'].includes(field))return 2
    return 1
  }
  function arrange({items,visible}) {
    if(items.length<=visible)return items
    // Promote urgent conditions, keeping the remaining slots in place and the overflow in catalog order.
    const rank=({field})=>control.includes(field)?4:field==='shield'||field==='holy'?3:field==='ftg_marked_by'?2:field==='jiedu_by'?1:0
    const slots=items.slice(0,visible)
    for(const item of items.slice(visible)){
      let victim=slots.length-1
      for(let i=0;i<slots.length;i++)if(rank(slots[i])<rank(slots[victim]))victim=i
      if(rank(item)>rank(slots[victim]))slots[victim]=item
    }
    return slots.concat(items.filter(item=>!slots.includes(item)))
  }
  function badgeSlots(items,space=108){
    let width=4,visible=0
    for(const {count} of items.slice(0,3)){
      const rest=items.length-visible-1
      width+=count?20+7*count.length:23
      if(visible&&width+(rest?14+7*String(rest).length:0)>space)break
      visible++
    }
    return visible
  }
  return {priority,arrange,badgeSlots}
})()
