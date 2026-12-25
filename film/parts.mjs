// Opens the real app with sample data and photos off, and keeps the markup and styles of the
// pieces the film uses, so they stay sharp and can move. Usage: node film/parts.mjs [work folder]
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { fileURLToPath, pathToFileURL } from "node:url";
import { chrome } from "./chrome.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const work = process.argv[2] || path.join(os.tmpdir(), "antardrashti-film"), look = process.argv.includes("--look");
const browser = await chrome(9602, path.join(work, "chrome-parts"));
try {
  const app = await browser.tab(pathToFileURL(path.join(here, "../index.html")).href, 1180, 900);
  await app.run(`(async()=>{
    const t=todayKey(), y=t.slice(0,4), ago=n=>addDays(t,-n);
    S.profile={name:"Bhakta",createdAt:y+"-01-01"};
    Object.assign(S.settings,{photos:false,toured:true,lastBackup:t});
    for(let k=y+"-01-01",i=0;k<=t;k=addDays(k,1),i++){
      const s=(i*7919%101)/101, full=s<.35+i/900;
      S.days[k]=full?{puja:true,mansi:5,prapti:true,mala:1,dandvat:5,pradakshina:5,reading:20,kirtan:20,gharsabha:true,darshan:true,niyam:true}:s<.93?{puja:true,mansi:5,prapti:i%2===0,mala:1,reading:i%3?15:0,niyam:i%4>0}:{puja:true};
    }
    S.days[t]={puja:true,mansi:5,prapti:false,mala:1,dandvat:5,pradakshina:5,reading:15};
    S.katha=[{id:"k1",url:"https://www.youtube.com/watch?v=sample",title:"Samp in the home",speaker:"",date:ago(2),summary:"Keep [[samp]] first, then the work goes well.",lessons:"Speak gently\\nSee the good in others",notes:""},{id:"k2",url:"",title:"Seeing mahima",speaker:"",date:ago(6),summary:"[[Mahima]] and [[samp]] grow together.",lessons:"",notes:""}];
    S.readings=[{id:"r1",scripture:"gita",part:"6.35",date:ago(1),summary:"#vairagya and steady effort settle the mind",notes:""},{id:"r3",scripture:"vato",part:"Prakaran 1",date:ago(4),summary:"#vairagya again, in his words",notes:""},{id:"r4",scripture:"gita",part:"3.20",date:ago(5),summary:"Names [[King Janak]]",notes:""},{id:"r2",scripture:"shikshapatri",part:"Shlok 4",date:ago(3),summary:"Names [[Mayaram Bhatt]]",notes:""}];
    S.vachNotes={"G1-2":{summary:"Mayaram Bhatt asks about #vairagya",notes:"[[King Janak]] is the example",updated:t}};
    S.terms={"vairagya":{name:"Vairagya",kind:"idea",meaning:"Detachment"},"king janak":{name:"King Janak",kind:"person",meaning:"A detached king"},"mayaram bhatt":{name:"Mayaram Bhatt",kind:"person",meaning:"A devotee"},"mahima":{name:"Mahima",kind:"idea",meaning:"Greatness"},"samp":{name:"Samp",kind:"idea",meaning:"Unity"}};
    S.mukhpath=[{id:"m1",title:"",scripture:"diksha",source:"Shlok 1–10",text:"",added:t,reviews:[],status:"learning"}];
    S.kirtan.plays=[]; for(let i=0;i<220;i++) S.kirtan.plays.push({ts:y+"-"+pad(Math.floor(12*Math.pow(i/220,.8)+(i%3)*.4)%12+1)+"-1"+i%9+"T06:00",track:"Kirtan "+(i%6+1),artist:"BAPS",ms:120000+i*7919%200000});
    S.praptiPick={day:t,q:"How can my daily work become seva?"};
    applyTheme(); render(); await document.fonts.ready;
  })()`);
  if (look) for (const t of ["today", "vanchan", "katha", "prapti", "mukhpath", "kirtan", "map", "insights"]) {
    await app.run(`go("${t}"); new Promise(r=>setTimeout(r,1200))`);
    fs.writeFileSync(path.join(work, `app-${t}.png`), await app.shot());
  }
  const parts = await app.run(`(async()=>{
    const pause=ms=>new Promise(r=>setTimeout(r,ms)), t0=todayKey(), one=s=>document.querySelector(s), out={};
    const keep=e=>{ // form values become markup, and names lose their rename pencils
      e.querySelectorAll("input").forEach(i=>i.setAttribute("value",i.value)); e.querySelectorAll("title,.pen").forEach(x=>x.remove());
      e.querySelectorAll("option:not(:checked)").forEach(x=>x.remove()); return e.outerHTML; };
    out.css=one("style").textContent;
    out.symbols=[...document.querySelectorAll("symbol")].map(s=>s.outerHTML).join("");
    out.today0=t0; out.vars=PAL_VARS; out.fonts={serif:fontOf().head,sans:fontOf().body};
    out.palettes=PALETTES.map(p=>({id:p.id,name:p.name,light:p.light,dark:p.dark}));
    out.widget=widgetData();
    go("vanchan"); out.chips=[...document.querySelectorAll(".chip")].map(c=>c.outerHTML);
    S.vach["G1-2"]=[t0]; openVach="G1-2"; render(); out.note=keep(one("#vDetail")); openVach=null;
    go("prapti"); out.vichar=keep(one(".vichar"));
    go("mukhpath"); out.mukh=keep(one(".grid2 .panel"));
    go("katha"); out.katha=keep(one("#kList"));
    go("kirtan"); out.kirtan=keep(one(".mid svg")); out.kirtanStats=keep(one(".stat:last-child"));
    go("insights"); out.year=keep(one(".chart .wide:not(.mid) svg[aria-label^='Daily completion']"));
    go("map"); await pause(2500); out.map={nodes:G.nodes.map(n=>({id:n.id,text:n.text,kind:n.kind,x:mPos.auto[n.id].x,y:mPos.auto[n.id].y})),links:G.links};
    go("today"); out.today=keep(one(".shell"));
    return out;
  })()`);
  parts.note1 = fs.readFileSync(path.join(here, "../mac/guide/note.svg"), "utf8");
  fs.writeFileSync(path.join(here, "parts.js"), "// Made by parts.mjs from the app itself, with sample data.\nwindow.PARTS = " + JSON.stringify(parts, null, 1) + ";\n");
  for (const k in parts) console.log(k, JSON.stringify(parts[k]).length);
} finally { browser.close(); }
