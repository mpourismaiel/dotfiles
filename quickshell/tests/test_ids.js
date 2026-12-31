// Offline test for ../pill/ids.js, the edits to favorites and pins. Run it with: node tests/test_ids.js
const fs=require("fs"),vm=require("vm"),assert=require("assert");
const box={};vm.runInNewContext(fs.readFileSync(__dirname+"/../pill/ids.js","utf8").replace(".pragma library",""),box);
const same=(got,want)=>assert.deepStrictEqual([...got],want);
const saved=Object.freeze(["ember","gone","atlas","iris"]), drawn=id=>id!=="gone";
same(box.list(undefined),[]);same(box.list(null),[]);
same(box.put(saved,"dune",true),["ember","gone","atlas","iris","dune"]);
same(box.put(saved,"atlas",true),saved);
same(box.put(saved,"atlas",false),["ember","gone","iris"]);
same(box.put(saved,"gone",false),["ember","atlas","iris"]); // What is not installed can go when it is asked for.
same(box.put(["a","b","a"],"a",false),["b"]);
same(box.toggle([],"é & co"),["é & co"]);same(box.toggle(["constructor"],"constructor"),[]);
same(box.reorder(saved,["iris","ember","atlas"]),["iris","gone","ember","atlas"]);
same(box.reorder(saved,["iris","ember"]),["iris","gone","atlas","ember"]); // An older view knows less. Nothing is lost.
same(box.reorder(saved,["iris","new","ember","atlas"]),["iris","gone","ember","atlas"]);
same(box.reorder(saved,[]),saved);
same(box.move(saved,"ember",1,drawn),["atlas","gone","ember","iris"]);
same(box.move(saved,"iris",-99,drawn),["iris","gone","ember","atlas"]);
same(box.move(saved,"ember",99,drawn),["atlas","gone","iris","ember"]);
same(box.move(saved,"gone",1,drawn),saved);same(box.move(saved,"nobody",1,drawn),saved);
console.log("PASS favorites and pins");
