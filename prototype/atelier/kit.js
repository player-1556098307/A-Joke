'use strict'
window.VARIANTS={}
window.modules=[]
window.K=(()=>{
  const src='../../assets/sky/'
  const e=x=>String(x??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
  const paths={
    power:"M12 2v10M7 5a9 9 0 1 0 10 0",cog:"M10 2h4l1 3 2 1 3-1 2 4-2 2v2l2 2-2 4-3-1-2 1-1 3h-4l-1-3-2-1-3 1-2-4 2-2v-2L2 9l2-4 3 1 2-1ZM16 12a4 4 0 1 1-8 0 4 4 0 1 1 8 0",
    back:'M20 12H4m7-7-7 7 7 7',next:'m9 5 7 7-7 7',arrow:'M3 12h18m-7-7 7 7-7 7',
    search:'M16 10a6.5 6.5 0 1 1-13 0 6.5 6.5 0 1 1 13 0Zm-2 5 7 6',close:'M5 5 19 19M19 5 5 19',
    refresh:'M19 8a8 8 0 1 0 .5 7M20 3v6h-6',check:'M3 12 9 18 21 5',plus:'M4 12H20 M12 4V20',minus:'M4 12H20',
    trophy:'M6 3H18V9a6 6 0 0 1-12 0ZM6 5H2q0 6 5 6m11-6h4q0 6-5 6m-5 4v6m-5 0h10',
    play:'M6 4 20 12 6 20Z',chart:'M4 5v15h17M9 16v-4m5 4V5m5 11V9',home:'M3 11 12 3l9 8m-16-1v11h5v-7h4v7h5V10',
    users:'M13 8a4 4 0 1 1-8 0 4 4 0 1 1 8 0ZM2 20c0-8 14-8 14 0M16 4q6 4 0 8m2 2q4 1 4 6',
    sword:'M6 15 17 4l5-2-2 6L10 18ZM4 13l8 8M3 21l5-5',phone:'M3 9V6Q12 1 21 6v3h-4l-1-2H8L7 9ZM9 11h6l6 6v3H3v-3ZM14 15a2 2 0 1 1-4 0 2 2 0 1 1 4 0',
    tower:'M2 21h20M6 21V11l4-3 2-6 2 6 4 3v10M10 21V11l2-3 2 3v10M3 21v-6l3-2m15 8v-6l-3-2',
    dice:'M5 3h14l2 2v14l-2 2H5l-2-2V5ZM7 7h.5M7 17h.5m9-10h.5m0 10h-.5M12 12h.5',
    adjust:'M3 7h4m4 0h10M3 17h11m4 0h3M7 5h4v4H7Zm7 10h4v4h-4Z',book:'M4 3h16v18H4ZM8 3v18M11 7h6m-6 4h6',
    copy:'M8 8h12v13H8ZM4 16V3h11',chat:'M3 4h18v13H9l-6 4ZM7 9h10m-10 4h7',clock:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0ZM12 6v6l4 3',
    eye:'M2 12Q12-3 22 12 12 27 2 12M15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
    bolt:'M15 2 4 14h7l-2 8 11-13h-7Z',repeat:'M3 10V6H20l-4-4m5 12v4H4l4 4',
    grid:'M3 3h7v7H3Zm11 0h7v7h-7ZM3 14h7v7H3Zm11 0h7v7h-7Z',expand:'M3 9V3h6m6 0h6v6M3 15v6h6m6 0h6v-6',compare:'M2 5h20v14H2ZM12 2v20',
    list:'M3 5h1m5 0h12M3 12h1m5 0h12M3 19h1m5 0h12',pause:'M8 5v14M16 5v14',menu:'M4 5h16M4 12h16M4 19h16'
  }
  function icon(i,d=20){return `<svg width="${d}" height="${d}" viewBox="0 0 24 24" aria-hidden="true" style="vertical-align:middle;flex:none" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="${paths[i]||paths.next}"/></svg>`}
  const profile=['mightgai','emiya','hashirama','caster','naruto','sasuke','sakura','sasuke2','minato','xiye','edohashirama','izuna','shisui','shisui_new','sakura_fy','mightgai_gate','naruto_fy','herta','big_herta','oberon']
  function sheet(id){const n=Math.max(0,profile.indexOf(id));return src+'profiles/stand_'+String(1+Math.floor(n/2)).padStart(2,'0')+'.png'}
  const image=(url,w,h,bg,more='')=>`<span aria-hidden="true" class="k-sprite" style="width:${w}px;height:${h}px;background:url('${url}') ${bg} no-repeat;${more}"></span>`
  function hero(id,w=320,h=420,full=false){
    const n=profile.indexOf(id),scale=Math.min(w/627,h/(full?1254:796)),size=scale*1254
    // Match the native two-part seam so the long skirt and headband keep their outlines.
    const x=(w-size*.5)/2-(n%2?size/2:0),y=full?(h-size)/2:0
    const edge=n%2?'100%':'0'
    const [top,bottom]=['minato','xiye'].includes(id)?[616,567]:['hashirama','caster'].includes(id)?[607,607]:[627,627]
    const seam=`polygon(${edge} 0,${top*100/1254}% 0,${top*100/1254}% 65.39%,${bottom*100/1254}% 65.39%,${bottom*100/1254}% 100%,${edge} 100%)`
    return `<span class="k-sprite" style="width:${w}px;height:${h}px;overflow:hidden;${full?'':'mask-image:linear-gradient(#000 70%, transparent)'}">${image(sheet(id),size,size,'0 0 / 100% 100%',`position:absolute;top:${y}px;left:${x}px;clip-path:${seam}`)}</span>`
  }
  function face(id,d=40){
    const marks=[[390,127,368],[895,131,356],[295,122,294],[934,181,314],[360,178,391],[937,192,353],[325,168,373],[922,154,335],[239,148,331],[944,191,346],[402,206,332],[969,172,319],[329,233,386],[966,156,373],[320,168,353],[945,163,340],[349,167,365],[909,236,334],[360,240,294],[874,165,278]]
    const [x,y,span]=marks[profile.indexOf(id)]||marks[0],ratio=d/span
    return image(sheet(id),d,d,`${d*.51-x*ratio}px ${Math.min(0,d*.42-y*ratio)}px / ${1254*ratio}px auto`)
  }
  function cell(name,i,x,y,d=42){
    return image(src+'arts/'+name+'.png',d,d,`${(i%x)/(x-1)*100}% ${Math.floor(i/x)/(y-1)*100}% / ${x*100}% ${y*100}%`)
  }
  function art(a,d=42){return a?cell(a[0]+'_skills',a[1],a[2],a[3],d):''}
  function skill(id,n,d=42){return ['mightgai','emiya','hashirama','caster'].includes(id)?cell(id+'_skills',n,3,3,d):art(CAST[id]?.skills[n]?.art,d)||face(id,d)}
  function apparition(id,d){
    const art=image('../../resources/portraits/'+id+'.png',d,d,'center / cover')
    return '<span class="y-echo">'+art+'<svg viewBox="0 0 100 100" aria-hidden="true" fill="none" stroke="#f7d58f" stroke-width="1.25">'+
      '<path d="M13 66V34Q14 15 50 3Q86 15 87 34V66M7 60 3 40l4-9 2 11M93 60l4-20-4-9-2 11"/>'+
      '<path d="M14 74 21 85 44 94M86 74 79 85 56 94M50 83l3 10-3 6-3-6Z" fill="#fbd582"/>'+
      '<path stroke-width=".6" d="M8 68V31Q17 10 44 3M92 68V31Q83 10 56 3M18 75l8 8 16 5M82 75l-8 8-16 5"/>'+
      '<path fill="#ffeba1" stroke="none" d="M13 45l1-7 4-1-4-1-1-6-1 6-5 1 5 1Zm74 0 1-7 4-1-4-1-1-6-1 6-5 1 5 1Z"/></svg></span>'
  }
  function actor(id,d=82,frame=0){
    if(['zeus_phase1','zeus_phase2','ruined_king','naruto_sage','sima_yi','gargoyle','berserker','sorcerer','medic'].includes(id))return apparition(id,d)
    let dir=['oberon','big_herta'].includes(id)?'heroes/four/':CAST[id]||id==='mightgai_gate'?'heroes/':'cast/'
    return image(src+dir+id+'.png',d,d,`${(frame%4)*100/3}% ${Math.floor(frame/4)*100}% / 400% 200%`)
  }
  const ids=['mightgai','emiya','hashirama','caster','minato','big_herta','oberon','sasuke']
  function party(s){
    if(s.group?.length)return s.group
    return [...new Set([s.char||'mightgai',...ids,'xiye','sakura'])].slice(0,s.count)
  }
  function outcome(s){
    const r=s.result,team=r==='team',lost=r==='lose',empty=r==='empty',win=r==='win'
    const title={win:'胜利',lose:'战斗结束',draw:'平局',early:'提前结算',team:'甲队获胜',empty:'未记录本局数据'}[r]
    const members=team?ids.slice(0,4):party(s)
    const players=empty?[]:members.map((id,i)=>{
      const who=i===0,won=team?i<2:lost?i===1:win&&who,hp=won?Math.min(CAST[id].hp,6-i):0
      return {id,name:CAST[id].name,me:who,won,status:hp?`剩余 ${hp} 血`:r==='early'&&i<3?'仍在场上':`第 ${[12,12,10,8,6,5,3,2][i]} 回合离场`,hits:[6,5,3,3,2,1,1,1][i],damage:[16,12,10,7,5,4,4,2][i],hp,seat:i+1}
    }).sort((a,b)=>b.won-a.won)
    const names=players.filter(p=>p.won).map(p=>p.name)
    return {title,players,winner:names.length?'胜者　'+names.join('、'):empty?'暂无战绩':'本局未决出胜者',summary:empty?'无记录':'12 回合   ·   3 次加赛'}
  }
  const rooms=[
    ['云上练习场','367219','自由混战',3,8],['深海来信','182436','2 对 2',3,4],['逆向阶梯','591283','自由混战',6,6],
    ['黄昏之后','713209','2 对 2',4,4,1],['今晚不加赛','427105','自由混战',2,4],
    ['远方的回声','586390','自由混战',1,8],['日冕旅人','902137','2 对 2',2,4],['风铃与鲸','750186','自由混战',1,2]
  ].map(([name,code,mode,n,max,busy])=>({name,code,mode,n,max,state:busy?'对战中':n===max?'已满':'可加入'}))
  function list(s){
    let all=rooms.filter(r=>(r.code+r.name).includes(s.query.trim())&&(s.filter==='全部模式'||s.filter===r.mode))
    let total=Math.max(1,Math.ceil(all.length/5)),page=Math.min(total,Math.max(s.page,1))
    return {total,page,rooms:all.slice((page-1)*5,page*5)}
  }
  // TowerGate dialogue, including the four return visits.
  const speeches=[
  [
    "（神官夹着圣典，眼皮都没抬）\n\n停。",
    "我是梅塔特隆，天书记官。塔里葬过一百零六个人，现在要葬第一百零七个。",
    "规矩只说一遍：死了就重来，直到你死够为止。\n你信慈悲？塔顶那点光，是钓饵。天堂从不怜惜走进去的人——它只怜惜走出来的。",
    "话已至此。你要进，我不拦。",
    "……但我劝你别回来自取其辱。"
  ],
  [
    "（梅塔特隆的笔停顿了一瞬，随即继续书写）\n\n回来了。第%s次。",
    "天书这一页记得很清楚：某年某日，一名无名旅人，死于塔内第%s层，被自己的影子所杀。笔触潦草，不值得我多看。",
    "你总说下次能行。每个死人都这么说。",
    "……这次，往上爬的时候，别再回头看。塔会记住你怕什么。你越怕，它越往下长。",
    "去吧。你欠这塔的次数，还没还清。"
  ],
  [
    "（梅塔特隆甚至没有抬头）又来了。第%s次。",
    "天书上你的那一页，墨迹都快透了。第%s层，还是老样子——你连自己的影子都打不过。",
    "你还真是有毅力——或者蠢。这两样东西在塔里没什么区别。",
    "知道吗？第一百零六个人也像你一样，来来回回走了十趟。后来他在塔里住下了，不走了。你猜他现在在哪？",
    "……算我没问。走吧，别让我把你的名字写进死人堆。"
  ],
  [
    "（梅塔特隆合上圣典，第一次直视你的眼睛）\n\n第%s次。",
    "……你变了。你有没有注意到？你的影子上长了东西。",
    "塔开始记住你了。每一次你倒下去，它就多记住你一点。你以为你在爬塔——其实塔也在爬你。",
    "天书上你的名字已经不是墨水写的了。是刻上去的。刻得很深。",
    "去吧。但下次回来的时候……如果还记得自己是谁，告诉我。我好奇。"
  ],
  [
    "……",
    "（梅塔特隆缓缓撕下天书的一页，捏碎，灰烬从指缝间落下）",
    "你知道我从来不删记录。一百零六个人，每个人我都记得清清楚楚。",
    "但你……你已经不算是记录了。你是一种……循环。",
    "……我把天书这一页撕了。出去，就当从未来过。",
    "（停顿很久）\n\n但如果你非要再进来——门永远开着。"
  ]
]
  function lines(s){
    if(!s.death)return speeches[0]
    const n=s.deaths||1,digits='零一二三四五六七八九'
    const number=k=>k<10?digits[k]:k<100?(k<20?'':digits[Math.floor(k/10)])+'十'+(k%10?digits[k%10]:''):String(k)
    return speeches[n<=2?1:n<=5?2:n<=9?3:4].map(line=>line.replace('%s',number(line.includes('%s层')?s.floor:n)))
  }
  const forge=[0,2,3].map(index=>{const {name,desc}=CAST.mightgai.skills[index];return {name,desc,index,target:true}})
  // Forge ignores ordinary resource checks. Keep the active effect here and the ordinary restriction on the skill card.
  forge[2].desc='造成 2 点伤害。分身抵挡一次伤害，聚气额外 +1。'
  const targets=['minato','big_herta','sasuke','oberon','caster','emiya','shisui_new'].map((id,i)=>({id,name:CAST[id].name,hp:[6,5,4,8,5,2,4][i],max:CAST[id].hp}))
  return {e,src,icon,hero,face,actor,cell,art,skill,party,outcome,rooms,list,lines,forge,targets,ids,
    times:[10,6,20,5,12,25],timeLabels:["猜拳","加赛","行动","招架与闪避","技能选择","尖塔祝福"]}
})()
