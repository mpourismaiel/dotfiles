// Habits grow into a forest: one tree per habit and week, taller with each day done.
// The same habit always grows the same kind of tree. Nothing extra is stored.
const canopies=[
  (h,c)=>'<path d="M0 '+-h+'L'+h*.3+' '+-h*.5+'H'+h*.16+'L'+h*.38+' '+-h*.16+'H'+-h*.38+'L'+-h*.16+' '+-h*.5+'H'+-h*.3+'Z" fill="'+c+'"/>',
  (h,c)=>'<circle cx="0" cy="'+-h*.68+'" r="'+h*.32+'" fill="'+c+'"/><circle cx="'+h*.2+'" cy="'+-h*.5+'" r="'+h*.2+'" fill="'+c+'"/><circle cx="'+-h*.21+'" cy="'+-h*.52+'" r="'+h*.22+'" fill="'+c+'"/>',
  (h,c)=>'<ellipse cx="0" cy="'+-h*.6+'" rx="'+h*.17+'" ry="'+h*.42+'" fill="'+c+'"/>',
  (h,c)=>'<ellipse cx="0" cy="'+-h*.82+'" rx="'+h*.42+'" ry="'+h*.14+'" fill="'+c+'"/><ellipse cx="'+h*.12+'" cy="'+-h*.66+'" rx="'+h*.26+'" ry="'+h*.1+'" fill="'+c+'"/>'
];
const leaves=["#74b06a","#8fbf5f","#5fa88a","#b5a94f"];
function forest(){
  const habits=list(journal.habits);
  if(!habits.length)return '<p>Add a habit. Each week grows a tree, taller with every day you keep it.</p>';
  const now=new Date(), monday=shift(now,-(now.getDay()+6)%7), weeks=8, W=640, H=118, base=96, col=W/weeks;
  let art="";
  for(let w=0;w<weeks;w++){
    const start=shift(monday,(w-weeks+1)*7), days=Array.from({length:7},(_,i)=>key(shift(start,i)));
    art+='<text x="'+(col*w+col/2)+'" y="113">'+(w===weeks-1?"This week":fmt(start,false,{day:"numeric",month:"short"}))+'</text>';
    habits.slice(0,6).forEach((habit,i)=>{
      const marks=days.map(d=>(habit.days||{})[d]), done=marks.filter(x=>x===1).length, frozen=marks.filter(x=>x===3).length, missed=marks.filter(x=>x===2).length;
      const n=Math.min(habits.length,6), x=col*w+9+(col-18)*(i+.5)/n, wide=Math.min(1,1.3/Math.sqrt(n));
      const tip=esc(habit.name).replaceAll('"',"&quot;")+" · "+done+" of 7 days";
      if(!done){art+='<g transform="translate('+x+' '+base+')"><title>'+tip+'</title>'+(frozen?'<circle cy="-3" r="3" fill="#a9cbe6"/>':missed?'<path class="stump" d="M-3 0V-6H3V0Z"/>':'<circle class="seed" cy="-1.5" r="1.5"/>')+'</g>';return}
      const h=(20+done*9.5);
      art+='<g transform="translate('+x+' '+base+') scale('+wide+' 1)"><title>'+tip+'</title><path class="trunk" d="M-1.6 0L-.8 '+-h*.6+'H.8L1.6 0Z"/>'+
        '<g class="canopy">'+canopies[i%4](h,frozen?"#a9cbe6":leaves[i%4])+'</g></g>';
    });
  }
  return '<svg class="forest" viewBox="0 0 '+W+' '+H+'" role="img" aria-label="Habit forest, last eight weeks"><path class="ground" d="M0 '+base+'Q160 '+(base-5)+' 320 '+base+'T640 '+base+'"/>'+art+'</svg>';
}
