// Tells the host which parts of its window take the pointer. The rest lets every click
// through to the app below. A Mac host checks the pointer itself and does not ask.
let regionMark="";
function sendRegions(){
  const box=(e,y,high)=>{const r=e.getBoundingClientRect(),x=Math.floor(r.left);y??=Math.floor(r.top);return [x,y,Math.ceil(r.right)-x,high??Math.ceil(r.bottom)-y]};
  const seen=e=>!e.hidden&&getComputedStyle(e).display!=="none", flying=dock.dataset.form?.startsWith("fan open")&&!dock.classList.contains("paged");
  // A satellite is taken up to the edge of the screen, and the gaps beside it are not.
  const apart=[...dock.querySelectorAll(".sat,.sats")];
  const bar=!seen(dock)?[]:flying?[...dock.querySelectorAll(".petal,.heart")].map(e=>box(e)):(apart.length?apart:[dock]).map(e=>box(e,0,dock.offsetHeight));
  // The page counts where it lands, not where it is while it drops in.
  const page=seen(root)?[[root.offsetLeft,root.offsetTop,root.offsetWidth,root.offsetHeight]]:[];
  const rows=bar.concat(page).filter(r=>r[2]>0&&r[3]>0);
  const mark=JSON.stringify(rows);
  if(mark!==regionMark){regionMark=mark;send("region",rows)}
}
if(HOST.regions){
  const size=new ResizeObserver(sendRegions);size.observe(dock);size.observe(root);
  new MutationObserver(sendRegions).observe(dock,{attributes:true,childList:true});
  // The keys of Fan fly out with a transform, which no observer sees, so look again after it.
  new MutationObserver(()=>{sendRegions();setTimeout(sendRegions,340);setTimeout(sendRegions,620)}).observe(root,{attributes:true,attributeFilter:["class","style"]});
  document.addEventListener("animationend",sendRegions);
  addEventListener("resize",()=>setTimeout(sendRegions,0));
}
