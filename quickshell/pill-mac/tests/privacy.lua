local probe=[=[
(()=>{
 const original=data, marker="Private test entry";
 try{
  data={...data,private:true};
  for(const page of ["tools","finance","windows","inbox","meeting","calendar","done","agenda","clipboard","weather"]){
    data.page=page;
    render();
    if(!root.querySelector(".privacySheet") || root.querySelector("input,aside,.letter,.eventCard,.windowRow"))return page;
  }
  data.page="idle";render();
  if(!root.innerText.includes("Private"))return "clock";
  data.page="home";render();
  quickKey="wifi";quickStatus({kind:"wifi",text:marker});
  return !root.innerText.includes(marker) && !!root.querySelector("[data-action=presentation].active")
 }finally{data=original;render()}
})()
]=]
pill.privacyTest=nil
pill.view:evaluateJavaScript(probe,function(v,e)pill.privacyTest=v or e end)
