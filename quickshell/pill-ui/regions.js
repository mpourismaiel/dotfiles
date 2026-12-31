// Tells the host which parts of its window take the pointer. The rest lets every click
// through to the app below. A Mac host checks the pointer itself and does not ask.
let regionMark="";
function sendRegions(){
  const parts=dock.dataset.form?.startsWith("fan open")&&!dock.classList.contains("paged")?[...dock.querySelectorAll(".petal,.heart")]:[dock];
  const rows=[...parts,root].filter(e=>!e.hidden&&getComputedStyle(e).display!=="none").map(e=>{
    const r=e.getBoundingClientRect(),x=Math.floor(r.left),y=Math.floor(r.top);
    return [x,y,Math.ceil(r.right)-x,Math.ceil(r.bottom)-y];
  }).filter(r=>r[2]>0&&r[3]>0);
  const mark=JSON.stringify(rows);
  if(mark!==regionMark){regionMark=mark;send("region",rows)}
}
if(HOST.regions){
  const size=new ResizeObserver(sendRegions);size.observe(dock);size.observe(root);
  new MutationObserver(sendRegions).observe(dock,{attributes:true,childList:true});
  // A page drops in with a transform, which no observer sees, so look again after it.
  new MutationObserver(()=>{sendRegions();setTimeout(sendRegions,340);setTimeout(sendRegions,620)}).observe(root,{attributes:true,attributeFilter:["class","style"]});
  document.addEventListener("animationend",sendRegions);
  addEventListener("resize",()=>setTimeout(sendRegions,0));
}
