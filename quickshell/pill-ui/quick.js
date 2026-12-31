// A short dwell lets the pointer cross neighboring icons on its way to the slider.
let hintTimer, quickKey="", lastQuick="";
const quickBox=()=>root.querySelector("#quick");
const requestQuick=(value,control)=>webkit.messageHandlers.pill.postMessage({action:"quick",value,control});
const quickLabels={wifi:"Wi-Fi",sound:"Sound",battery:"Battery",bluetooth:"Bluetooth"};
function hint(button,immediate=false){
  clearTimeout(hintTimer);
  if(!button || !quickBox())return;
  const {action,value}=button.dataset;
  const key=action==="settings"||action==="net"?value:action+"/"+value;
  if(key===quickKey)return;
  hintTimer=setTimeout(()=>{
    if(!button.isConnected || !quickBox()) return;
    quickKey=key;
    lastQuick="";
    const box=quickBox();
    box.textContent=button.title || value;
    if(quickLabels[key]){
      box.textContent=quickLabels[key]+" …";
      requestQuick(key);
    }else if(value==="inbox") box.textContent="Notifications · "+alerts.length;
    else if(value==="clipboard") box.textContent=data.capture?"Clipboard history":"Clipboard history off";
    else if(action==="capture") box.textContent="Capture a selection";
    if(!reduced.matches)box.animate([{opacity:.3,transform:"translateX(-6px)"},{opacity:1,transform:"none"}],{duration:280});
  },immediate?0:180);
}
function paintVolume(slider){
  const percent=slider.value+"%";
  paintRange(slider);
  slider.setAttribute("aria-valuetext",percent);
  slider.nextElementSibling.textContent=percent;
}
function quickStatus(s){
  trayState[s.kind]=s;
  if(data.page==="tray")return trayPaint();
  const box=quickBox();
  if(!box || s.kind!==quickKey)return;
  if(data.private && ["wifi","bluetooth"].includes(s.kind)){box.textContent=quickLabels[s.kind]+" · Private";return}
  const signature=JSON.stringify(s);
  if(lastQuick===signature && s.kind!=="sound")return;
  lastQuick=signature;
  if(s.kind==="sound" && s.level!=null){
    if(!box.querySelector("input")){
      box.innerHTML='<button id="mute" aria-label="Mute output"></button><input aria-label="Output volume" type="range" min="0" max="100"><output></output>';
      box.querySelector("input").oninput=e=>{
        paintVolume(e.target);
        requestQuick("sound",+e.target.value);
      };
      box.querySelector("button").onclick=()=>requestQuick("sound","mute");
    }
    const mute=box.querySelector("#mute");
    mute.title=s.muted?"Unmute":"Mute";
    mute.setAttribute("aria-pressed",String(!!s.muted));
    mute.innerHTML=s.muted
      ? '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="M3 9h4l5-5v16l-5-5H3zM16 9l6 6m0-6-6 6"/></svg>'
      : icon("Sound");
    const slider=box.querySelector("input");
    if(!slider.matches(":active")){
      slider.value=Math.round(s.level);
      paintVolume(slider);
    }
    return;
  }
  box.innerHTML="<small>"+quickLabels[s.kind]+"</small><span></span>";
  const detail=box.querySelector("span");
  detail.textContent=detail.title=s.text;
  function control(label,title,fn){
    const button=document.createElement("button");
    button.textContent=label;button.title=title;button.onclick=fn;
    box.append(button);
  }
  if(s.kind==="wifi" && s.private)
    control("Show name","Request Location Services access for Wi-Fi names",()=>requestQuick("wifi","request"));
  if(s.kind==="bluetooth" && s.canToggle)
    control(s.on?"Turn off":"Turn on","Change Bluetooth power",e=>{
      e.currentTarget.disabled=true;
      e.currentTarget.textContent="…";
      lastQuick="";
      requestQuick("bluetooth",s.on?"off":"on");
    });
}
function inspectControl(e){
  const b=e.target.closest("button");
  if(e.target.closest("#quick")){clearTimeout(hintTimer);return;}
  if(b && b!==e.relatedTarget?.closest?.("button"))hint(b,e.type==="focusin");
}
root.addEventListener("pointerover",inspectControl);
root.addEventListener("focusin",inspectControl);
root.addEventListener("pointerout",e=>{
  if(e.target.closest("button") && !e.relatedTarget?.closest?.("button"))clearTimeout(hintTimer);
});
setInterval(()=>{
  if(!quickBox())return;
  const time=root.querySelector("b");
  if(time)time.textContent=clock();
  if(quickLabels[quickKey] && !quickBox().querySelector(":active")) requestQuick(quickKey);
},3000);

// WebKit may not dispatch hover events until this non-activating panel is clicked.
function trackPointer([x,y]){
  Scenes.pointer(x,y);
  if(!quickBox())return;
  const node=document.elementFromPoint(x,y);
  const b=node?.closest('button');
  if(!b || node.closest('#quick')) clearTimeout(hintTimer);
  else if(b!==lastTarget) hint(b);
  lastTarget=b;
}
let lastTarget;
