// Store compressed snapshots, with independent undo stacks per page.
let boards=[[]],boardIndex=0,ink="#fa795e",weight=4,boardCanvas=null;
function studioPanel(){
  return '<div class="row">'+btn("‹","studio","prev")+(boardIndex+1)+" / "+boards.length+
    btn("›","studio","next")+btn("+ Page","studio","add")+btn("Paste image","studio","paste")+
    btn("Undo","studio","undo")+btn("Clear","studio","clear")+btn("Copy","studio","copy")+btn("Save PNG","studio","save")+
    '<input type="color" id="ink" value="'+ink+'"><input id="weight" aria-label="Brush width in pixels" type="range" min="1" max="25" value="'+weight+'"></div>'+
    btn("Save all pages","studio","archive")+btn("Append saved pages","studio","restore")+
    '<canvas id="board" width="1280" height="640"></canvas><small id="studioStatus">Draw with the pointer. Drag to select a crop while holding Shift.</small>';
}
function setupBoard(){
  const canvas=root.querySelector("#board");
  if(!canvas)return;
  boardCanvas=canvas;
  const ctx=canvas.getContext("2d");
  const coords=e=>[e.offsetX*canvas.width/canvas.clientWidth,e.offsetY*canvas.height/canvas.clientHeight];
  let start=null,prev=null,base;
  ctx.fillStyle="#211e1c";ctx.fillRect(0,0,1280,640);
  const snap=boards[boardIndex].at(-1);if(snap)studioImage(snap,false);
  canvas.onpointerdown=e=>{
    canvas.setPointerCapture(e.pointerId);start=prev=coords(e);
    base=e.shiftKey?ctx.getImageData(0,0,1280,640):null;
    ink=root.querySelector("#ink").value;weight=+root.querySelector("#weight").value;
  };
  canvas.onpointermove=e=>{
    if(!start)return;
    const pt=coords(e);
    if(base){ctx.putImageData(base,0,0);ctx.strokeStyle="#fff";ctx.lineWidth=2;ctx.strokeRect(...start,pt[0]-start[0],pt[1]-start[1]);return}
    ctx.lineWidth=weight;ctx.lineCap="round";ctx.strokeStyle=ink;ctx.beginPath();ctx.moveTo(...prev);ctx.lineTo(...pt);ctx.stroke();prev=pt;
  };
  canvas.onpointerup=e=>{
    if(!start)return;
    if(base){
      ctx.putImageData(base,0,0);
      const [x,y]=coords(e),w=Math.abs(x-start[0]),h=Math.abs(y-start[1]);
      if(w>3&&h>3){
        const temp=document.createElement("canvas");
        temp.width=1280;temp.height=640;
        temp.getContext("2d").putImageData(base,0,0);
        const s=Math.min(1280/w,640/h);
        ctx.fillRect(0,0,1280,640);
        ctx.drawImage(temp,Math.min(x,start[0]),Math.min(y,start[1]),w,h,(1280-w*s)/2,(640-h*s)/2,w*s,h*s);
      }
    }
    start=null;storeBoard();
  };
}
function storeBoard(){
  const stack=boards[boardIndex];stack.push(boardCanvas.toDataURL());
  if(stack.length>64)stack.shift();
}
function studioImage(url,save=true){
  const canvas=boardCanvas;
  if(!url||!canvas?.isConnected)return;
  const img=new Image();
  img.onload=()=>{
    if(!canvas.isConnected)return;
    const s=Math.min(canvas.width/img.width,canvas.height/img.height);
    canvas.getContext("2d").drawImage(img,(1280-img.width*s)/2,(640-img.height*s)/2,img.width*s,img.height*s);
    if(save)storeBoard();
  };img.src=url;
}
function reviewCapture(image){
  if(data.private||data.page!=="tools")return;
  tool="Studio";
  restorePages([image]);
}
function restorePages(pages){
  if(!Array.isArray(pages)||!pages.length||data.private)return;
  boardIndex=boards.length;
  boards.push(...pages.map(p=>p?[p]:[]));
  render();
}
function studioAction(v){
  if(v==="archive")return send("studioArchive",boards.map(stack=>stack.at(-1)||""));
  if(v==="restore")return send("studioRestore");
  if(v==="paste")return send("studioPaste");
  if(v==="copy"||v==="save")return send("studioExport",{save:v==="save",image:boardCanvas.toDataURL()});
  if(v==="prev"&&boardIndex>0)boardIndex--;
  if(v==="next"&&boardIndex+1<boards.length)boardIndex++;
  if(v==="add"){boardIndex=boards.length;boards.push([])}
  if(v==="undo")boards[boardIndex].pop();
  if(v==="clear"){boardCanvas.getContext("2d").fillRect(0,0,1280,640);storeBoard()}
  render();
}
