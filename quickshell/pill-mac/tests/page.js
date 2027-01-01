// The joined page in Node, with a pretend document. untrusted.js and suggest.js use it.
const vm=require("vm"),{script}=require("./bundle.js");
// A pretend element: it keeps what is written to it and swallows the rest.
function element(){
  const kept={},children={};
  return new Proxy(function(){},{
    get(_,k){
      if(k in kept)return kept[k];
      if(k===Symbol.toPrimitive)return()=>"";
      if(k===Symbol.iterator)return function*(){};
      if(k==="querySelectorAll"||k==="getAnimations")return()=>[];
      if(k==="closest"||k==="then")return k==="then"?undefined:()=>null;
      if(k==="getContext")return kind=>kind==="2d"?element():null;
      if(k==="matches"||k==="contains")return()=>false;
      if(k==="querySelector")return s=>children[s]??=element();
      if(["clientWidth","clientHeight","width","height"].includes(k))return 0;
      return children[k]??=element();
    },
    set(_,k,v){kept[k]=v;return true},
    apply:()=>element(),construct:()=>element()
  });
}
// box.sent holds what the page told its host.
module.exports.page=(on={platform:"mac"})=>{
  const parts={},document=element();
  document.querySelector=s=>parts[s]??=element();
  document.querySelectorAll=()=>[];
  document.createElement=()=>element();
  document.fonts={ready:{then(){}},load:()=>({then(){}})};
  const box={console,document,sent:[],Intl,URL,CSS:{escape:s=>s},
    matchMedia:()=>({matches:true,addEventListener(){}}),setInterval(){},setTimeout(){},clearTimeout(){},
    requestAnimationFrame(){},cancelAnimationFrame(){},addEventListener(){},getComputedStyle:()=>({getPropertyValue:()=>"#101010"}),
    devicePixelRatio:1,innerWidth:1600,Image:element(),Path2D:element(),OffscreenCanvas:element(),ImageData:element(),
    MutationObserver:class{observe(){}},ResizeObserver:class{observe(){}},IntersectionObserver:class{observe(){}unobserve(){}disconnect(){}},FormData:class{}};
  box.window=box.self=box;
  box.webkit={messageHandlers:{pill:{postMessage:m=>box.sent.push(m)}}};
  vm.createContext(box);vm.runInContext(script(on),box,{filename:"joined Pill scripts"});
  return {box,run:code=>vm.runInContext(code,box)};
};
