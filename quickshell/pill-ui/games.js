// Three small games. State outlives a redraw, and closing the Pill pauses them.
let game="Snake",play=null,gameTimer=null;
const gameList=["Snake","Tetris","Minesweeper"];
const pieces=[[[1,1,1,1]],[[1,1],[1,1]],[[0,1,0],[1,1,1]],[[0,1,1],[1,1,0]],[[1,1,0],[0,1,1]],[[1,0,0],[1,1,1]],[[0,0,1],[1,1,1]]];
const best=name=>(journal.scores||{})[name];
function saveScore(value,lower=false){
  const old=best(game);
  if(data.private||(old!=null&&(lower?old<=value:old>=value)))return;
  journal.scores={...(Array.isArray(journal.scores)?{}:journal.scores),[game]:value};
  send("journal",journal);
}
function gamesPanel(){
  const hint={Snake:"Arrow keys to steer.",Tetris:"Arrows move and turn. Space drops.",Minesweeper:"Click to open. Right-click to flag."}[game];
  const record=best(game);
  return '<div class="row">'+gameList.map(g=>btn(g,"gamePick",g,g===game?"active":"")).join("")+'<i class="push"></i><span id="gameScore"></span></div>'+
    '<div class="gameStage"><canvas id="game" tabindex="0" width="'+(game==="Tetris"?440:game==="Snake"?960:720)+'" height="'+(game==="Tetris"?720:game==="Snake"?640:648)+'"></canvas></div>'+
    '<p>'+hint+' '+(game==="Minesweeper"?"":"P pauses. ")+(record!=null?"Best: "+record+(game==="Minesweeper"?" s":"")+".":"")+'</p>';
}
const palette=()=>{const s=getComputedStyle(document.documentElement),v=n=>s.getPropertyValue(n).trim();return {bg:v("--tile"),line:v("--rule"),ink:v("--ink"),a:v("--red"),b:v("--gold"),dim:v("--dim")}};
function newGame(){
  if(game==="Snake")play={name:game,snake:[[8,8],[7,8],[6,8]],dir:[1,0],turns:[],score:0,state:"ready",food:[16,8]};
  if(game==="Tetris"){play={name:game,grid:Array.from({length:18},()=>Array(11).fill(0)),score:0,lines:0,state:"ready"};spawn()}
  if(game==="Minesweeper")play={name:game,cells:null,open:new Set(),flags:new Set(),state:"ready",began:0};
}
function gameAction(a,v){
  if(a==="gamePick"&&v!==game){game=v;play=null;render()}
}
function setupGame(){
  const canvas=root.querySelector("#game");
  if(!canvas){if(play?.state==="on"&&play.name!=="Minesweeper")play.state="paused";return}
  if(play?.name!==game)newGame();
  canvas.onclick=e=>{canvas.focus();if(game==="Minesweeper")dig(e,false);else if(play.state!=="on")startGame()};
  canvas.oncontextmenu=e=>{e.preventDefault();if(game==="Minesweeper")dig(e,true)};
  drawGame();document.fonts.ready.then(drawGame);
}
function startGame(){
  if(play.state==="over")newGame();
  play.state="on";tickGame();
}
function tickGame(){
  clearTimeout(gameTimer);
  if(play?.state!=="on"||play.name==="Minesweeper")return;
  if(!root.querySelector("#game")||data.page!=="tools"){play.state="paused";return}
  play.name==="Snake"?slither():drop();
  drawGame();
  gameTimer=setTimeout(tickGame,play.name==="Snake"?Math.max(65,140-play.score*2):Math.max(90,620-Math.floor(play.lines/8)*70));
}
function endGame(){play.state="over";saveScore(play.score)}
function slither(){
  const turn=play.turns.shift();
  if(turn&&(turn[0]!==-play.dir[0]||turn[1]!==-play.dir[1]))play.dir=turn;
  const [x,y]=play.snake[0], head=[x+play.dir[0],y+play.dir[1]];
  const eats=head[0]===play.food[0]&&head[1]===play.food[1];
  const body=eats?play.snake:play.snake.slice(0,-1);
  if(head[0]<0||head[1]<0||head[0]>=24||head[1]>=16||body.some(p=>p[0]===head[0]&&p[1]===head[1]))return endGame();
  play.snake=[head,...body];
  if(eats){
    play.score++;
    const free=[];
    for(let i=0;i<384;i++)if(!play.snake.some(p=>p[0]===i%24&&p[1]===Math.floor(i/24)))free.push([i%24,Math.floor(i/24)]);
    if(!free.length)return endGame();
    play.food=free[Math.floor(Math.random()*free.length)];
  }
}
function fits(shape,x,y){return shape.every((r,j)=>r.every((c,i)=>!c||(x+i>=0&&x+i<11&&y+j<18&&(y+j<0||!play.grid[y+j][x+i]))))}
function spawn(){
  const id=play.next??Math.floor(Math.random()*7);
  play.next=Math.floor(Math.random()*7);
  play.piece={shape:pieces[id],id:id+1,x:4,y:0};
  if(!fits(play.piece.shape,4,0))endGame();
}
function drop(){
  const p=play.piece;
  if(fits(p.shape,p.x,p.y+1)){p.y++;return true}
  p.shape.forEach((r,j)=>r.forEach((c,i)=>{if(c)play.grid[p.y+j][p.x+i]=p.id}));
  const left=play.grid.filter(r=>r.some(c=>!c)), cleared=18-left.length;
  play.grid=[...Array.from({length:cleared},()=>Array(11).fill(0)),...left];
  play.lines+=cleared;play.score+=[0,100,300,500,800][cleared];
  spawn();return false;
}
function dig(e,flag){
  if(play.state==="over"){newGame();drawGame();return}
  const c=e.target, i=Math.floor(e.offsetX/c.clientWidth*10)+10*Math.floor(e.offsetY/c.clientHeight*9);
  if(i<0||i>89)return;
  const near=n=>[-11,-10,-9,-1,1,9,10,11].map(d=>n+d).filter(m=>m>=0&&m<90&&Math.abs(m%10-n%10)<2);
  if(flag){if(!play.open.has(i))play.flags.has(i)?play.flags.delete(i):play.flags.add(i);return drawGame()}
  if(play.flags.has(i))return;
  if(!play.cells){
    // The first click and its neighbours are always clear.
    const safe=new Set([i,...near(i)]), pool=Array.from({length:90},(_,n)=>n).filter(n=>!safe.has(n));
    play.mines=new Set();
    while(play.mines.size<12)play.mines.add(pool[Math.floor(Math.random()*pool.length)]);
    play.cells=Array.from({length:90},(_,n)=>near(n).filter(m=>play.mines.has(m)).length);
    play.state="on";play.began=Date.now();
  }
  if(play.mines.has(i)){play.state="over";play.lost=true;return drawGame()}
  const queue=[i];
  while(queue.length){const n=queue.pop();if(play.open.has(n)||play.flags.has(n))continue;play.open.add(n);if(!play.cells[n])queue.push(...near(n))}
  if(play.open.size===78){play.state="over";play.lost=false;play.score=Math.round((Date.now()-play.began)/1000);saveScore(play.score,true)}
  drawGame();
}
function drawGame(){
  const canvas=root.querySelector("#game");
  if(!canvas||!play)return;
  const g=canvas.getContext("2d"), c=palette(), W=canvas.width, H=canvas.height;
  g.fillStyle=c.bg;g.fillRect(0,0,W,H);
  const cell=(x,y,s,color)=>{g.fillStyle=color;g.fillRect(x*s+2,y*s+2,s-4,s-4)};
  if(play.name==="Snake"){
    play.snake.forEach((p,i)=>cell(p[0],p[1],40,i?c.a:c.ink));
    g.fillStyle=c.b;g.beginPath();g.arc(play.food[0]*40+20,play.food[1]*40+20,13,0,7);g.fill();
  }
  if(play.name==="Tetris"){
    const tones=[,c.a,c.b,c.ink,c.dim,c.a,c.b,c.ink];
    play.grid.forEach((r,y)=>r.forEach((v,x)=>v?cell(x,y,40,tones[v]):cell(x,y,40,"transparent")));
    g.strokeStyle=c.line;for(let x=1;x<11;x++){g.beginPath();g.moveTo(x*40,0);g.lineTo(x*40,H);g.stroke()}
    const p=play.piece;p.shape.forEach((r,j)=>r.forEach((v,i)=>v&&cell(p.x+i,p.y+j,40,tones[p.id])));
  }
  if(play.name==="Minesweeper"){
    const over=play.state==="over";
    g.font="600 34px "+getComputedStyle(root).fontFamily;g.textAlign="center";g.textBaseline="middle";
    for(let i=0;i<90;i++){
      const x=i%10,y=Math.floor(i/10),open=play.open.has(i),mine=over&&play.mines?.has(i);
      cell(x,y,72,open?c.bg:c.line);
      g.fillStyle=mine||play.flags.has(i)?c.a:c.ink;
      const mark=mine?"●":play.flags.has(i)?"▲":open&&play.cells[i]?play.cells[i]:"";
      g.fillText(mark,x*72+36,y*72+38);
    }
  }
  const text={ready:play.name==="Minesweeper"?"":"Click to start",paused:"Paused",over:play.name==="Minesweeper"?(play.lost?"Boom. Click for a new field":"Cleared in "+play.score+" s"):"Game over · "+play.score}[play.state];
  if(text){
    g.globalAlpha=.78;g.fillStyle=c.bg;g.fillRect(0,H/2-48,W,96);g.globalAlpha=1;
    g.fillStyle=c.ink;g.font="600 32px "+getComputedStyle(root).fontFamily;g.textAlign="center";g.textBaseline="middle";g.fillText(text,W/2,H/2);
  }
  const score=root.querySelector("#gameScore");
  if(score)score.textContent=play.name==="Minesweeper"?12-play.flags.size+" left":"Score "+play.score;
}
function playKey(e){
  if(data.page!=="tools"||tool!=="Games"||!play||e.metaKey||e.ctrlKey||e.altKey||play.name==="Minesweeper")return false;
  const move={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[e.key];
  if(!move&&e.key!==" "&&e.key.toLowerCase()!=="p")return false;
  if(e.key.toLowerCase()==="p"){if(play.state==="on")play.state="paused";else if(play.state==="paused")startGame()}
  else if(play.state!=="on")startGame();
  else if(play.name==="Snake"){if(move&&play.turns.length<3)play.turns.push(move)}
  else{
    const p=play.piece;
    if(e.key===" ")while(drop());
    else if(move[0]){if(fits(p.shape,p.x+move[0],p.y))p.x+=move[0]}
    else if(move[1]>0)drop();
    else{
      const turned=p.shape[0].map((_,i)=>p.shape.map(r=>r[i]).reverse());
      const kick=[0,-1,1,-2].find(d=>fits(turned,p.x+d,p.y));
      if(kick!=null){p.shape=turned;p.x+=kick}
    }
  }
  drawGame();e.preventDefault();return true;
}
