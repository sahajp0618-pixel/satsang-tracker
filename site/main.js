const $=s=>document.querySelector(s), $$=s=>[...document.querySelectorAll(s)], calm=matchMedia("(prefers-reduced-motion:reduce)").matches;
document.documentElement.classList.add("js");

/* the quick panel */
const items=[["Morning puja",1],["Mansi puja",3,5],["Praptino vichar",0],["Malas",1,1],["Dandvats",0,5],["Shastra reading",0,15," min",5],["Kirtan",0,15," min",5],["Mandir darshan",0]];
const rows=$("#rows"), notch=$("#notch"), lip=$("#lip");
items.forEach((it,i)=>{const [name,,goal,unit=""]=it, li=document.createElement("li");
  li.innerHTML=goal?`<span>${name}<small>of ${goal}${unit}</small></span><span class="st"><button aria-label="Less: ${name}">−</button><b></b><button aria-label="More: ${name}">+</button></span>`
    :`<span>${name}</span><button class="tk" aria-label="${name}"><i></i><svg viewBox="0 0 24 24"><path d="M5.500 12.500l4.300 4.300L18.500 7.800" pathLength="100"/></svg></button>`;
  rows.append(li);
  li.querySelectorAll("button").forEach((b,j)=>b.onclick=()=>{it[1]=goal?Math.max(0,it[1]+(j?1:-1)*(it[4]||1)):it[1]?0:1;draw();});
});
const done=it=>it[1]>=(it[2]||1);
let shown=items.length;
function draw(){
  [...rows.children].forEach((li,i)=>{const it=items[i];if(it[2]){li.querySelector(".st b").textContent=it[1];li.querySelector(".st").classList.toggle("met",done(it));}else li.querySelector(".tk").setAttribute("aria-pressed",!!it[1]);});
  shown=matchMedia("(max-width:560px)").matches?4:items.length; const l=items.slice(0,shown), n=l.filter(done).length;
  $("#count").textContent=`${n} of ${shown}`; $(".ring").style.setProperty("--left",100-n/shown*100);
}
draw(); matchMedia("(max-width:560px)").onchange=draw;
$("#date").textContent=new Date().toLocaleDateString("en-US",{weekday:"long",month:"long",day:"numeric"});
const set=open=>{notch.dataset.state=open?"open":"shut";lip.setAttribute("aria-expanded",open);if(!open)kept=false;};
let kept=false, bye; // a mouse opens it by coming close, like the app; a click keeps it open
lip.onclick=()=>{const open=notch.dataset.state==="open";if(open&&!kept&&lip.matches(":hover")&&matchMedia("(hover:hover)").matches){kept=true;return;}set(!open);kept=!open;};
notch.onpointerenter=e=>{if(e.pointerType==="mouse"){clearTimeout(bye);set(true);}};
notch.onpointerleave=e=>{if(e.pointerType==="mouse"&&!kept)bye=setTimeout(()=>{if(!notch.contains(document.activeElement)||!notch.classList.contains("shutout"))set(false);},260);};
notch.onkeydown=e=>{if(e.key==="Escape"){set(false);lip.focus();}};
/* lock it, then any four numbers open it */
const pin=$("#pin"), inp=$("#pinIn"), boxes=$$("#boxes i"); boxes.forEach((b,i)=>b.style.setProperty("--n",i));
const marks=()=>boxes.forEach((b,i)=>{b.classList.toggle("on",i<inp.value.length);b.classList.toggle("at",i===inp.value.length);});
$("#lock").onclick=()=>{notch.classList.add("shutout");const h=$("#sheet").offsetHeight;rows.hidden=true;rows.style.display="none";$("#lock").hidden=true;$("#lock").style.display="none";pin.hidden=false;$("#boxes").classList.remove("ok");inp.disabled=false;inp.value="";marks();$("#sheet").style.minHeight=h+"px";inp.focus({preventScroll:true});};
inp.oninput=()=>{inp.value=inp.value.replace(/\D/g,"").slice(0,4);marks();
  if(inp.value.length===4){inp.disabled=true;$("#boxes").classList.add("ok");$("#pinMsg").textContent="Unlocked.";
    setTimeout(()=>{notch.classList.remove("shutout");pin.hidden=true;rows.style.display="";$("#lock").style.display="";$("#lock").hidden=false;$("#sheet").style.minHeight="";$("#pinMsg").textContent="Enter your PIN to see today's progress. Any four numbers work here.";$("#lock").focus({preventScroll:true});},calm?500:1250);}};

/* the film */
const v=$("#vid"), scr=$("#screen");
$("#play").onclick=()=>{v.controls=true;v.play();v.focus({preventScroll:true});};
v.onplay=()=>scr.classList.add("playing"); v.onended=()=>{v.controls=false;v.load();scr.classList.remove("playing");};
new IntersectionObserver(e=>{if(!e[0].isIntersecting)v.pause();}).observe(scr);

/* 262 Vachanamruts and the 11 additional ones */
const parts=[["Gadhada I",78],["Sarangpur",18],["Kariyani",12],["Loya",18],["Panchala",7],["Gadhada II",67],["Vartal",20],["Amdavad",3],["Gadhada III",39]];
const names=parts.flatMap(([n,c])=>Array.from({length:c},(_,i)=>`${n}-${i+1}`)).concat(["Amdavad 4","Amdavad 5","Amdavad 6","Amdavad 7","Amdavad 8","Ashlali 1","Jetalpur 1","Jetalpur 2","Jetalpur 3","Jetalpur 4","Jetalpur 5"]);
const grid=$("#grid"), cells=names.map((n,i)=>{const c=document.createElement("i");if(i>261)c.className="x";c.dataset.i=i;grid.append(c);return c;});
const tally=()=>$("#vCount").textContent=`${cells.filter(c=>c.classList.contains("on")).length} of ${names.length} read`;
const sample=[]; for(let i=0,s=7;sample.length<92;i++){s=(s*16807)%2147483647;const k=s%273;if((k<64||s%5<2)&&!sample.includes(k))sample.push(k);}
sample.sort((a,b)=>a-b); tally();
new IntersectionObserver((e,o)=>{if(!e[0].isIntersecting)return;o.disconnect();sample.forEach((k,i)=>setTimeout(()=>{cells[k].classList.add("on");tally();},calm?0:i*17));},{threshold:.15}).observe(grid);
grid.onpointerover=e=>{const i=e.target.dataset.i;if(i)$("#vName").textContent=names[i];};
grid.onclick=e=>{const i=e.target.dataset.i;if(i){e.target.classList.toggle("on");$("#vName").textContent=names[i];tally();cur=+i;}};
let cur=0;
grid.onkeydown=e=>{const w=getComputedStyle(grid).gridTemplateColumns.split(" ").length, by={ArrowRight:1,ArrowLeft:-1,ArrowDown:w,ArrowUp:-w}[e.key], c=cells[cur];
  if(by){e.preventDefault();c.classList.remove("cur");cur=Math.max(0,Math.min(272,cur+by));cells[cur].classList.add("cur");}else if(e.key==="Enter"||e.key===" "){e.preventDefault();c.classList.toggle("on");tally();}else return;
  $("#vName").textContent=names[cur];};
grid.onfocus=()=>{if(grid.matches(":focus-visible"))cells[cur].classList.add("cur");};grid.onblur=()=>cells[cur].classList.remove("cur");

/* the Manan map: words light up their links, and dots can be dragged */
const NS="http://www.w3.org/2000/svg", map=$("#map");
const N={me:[388,330,"Antardrashti","me",17],vac:[210,240,"Vachanamrut","hub",13],git:[560,470,"Bhagavad Gita","hub",13],kat:[590,205,"Katha","hub",13],shi:[205,470,"Shikshapatri","hub",13],
  g2:[310,120,"Gadhada I-2","",10],vai:[455,85,"Vairagya","",14],jan:[120,95,"King Janak","",10],may:[80,350,"Mayaram Bhatt","",10],g6:[690,360,"Gita 6.35","",10],sam:[690,95,"On samp","",10],pan:[395,575,"Panchvishays","todo",10]};
const L=[["me","vac"],["me","git"],["me","kat"],["me","shi"],["vac","g2"],["g2","vai"],["g2","jan"],["g2","may"],["shi","may"],["git","g6"],["g6","vai"],["kat","sam"],["sam","vai"],["shi","pan"],["git","pan"]];
const el=(t,a,p)=>{const x=document.createElementNS(NS,t);for(const k in a)x.setAttribute(k,a[k]);p.append(x);return x;};
const lines=L.map(([a,b])=>Object.assign(el("line",{pathLength:1},map),{a,b})), dots={};
for(const k in N){const [,,t,c,r]=N[k], g=el("g",{class:c},map);el("circle",{r:26,style:"fill:transparent;stroke:none"},g);el("circle",{r},g);el("text",{y:r+22},g).textContent=t;dots[k]=g;}
const place=()=>{for(const k in N)dots[k].setAttribute("transform",`translate(${N[k][0]} ${N[k][1]})`);lines.forEach(l=>{const [x1,y1]=N[l.a],[x2,y2]=N[l.b];l.setAttribute("x1",x1);l.setAttribute("y1",y1);l.setAttribute("x2",x2);l.setAttribute("y2",y2);});};
place();
const light=k=>{map.classList.toggle("pick",!!k);lines.forEach(l=>l.classList.toggle("lit",l.a===k||l.b===k));for(const n in dots)dots[n].classList.toggle("lit",n===k||L.some(([a,b])=>(a===k&&b===n)||(b===k&&a===n)));$$("[data-w]").forEach(b=>b.classList.toggle("on",b.dataset.w===k));};
$$("[data-w]").forEach(b=>{b.onpointerenter=b.onfocus=b.onclick=()=>light(b.dataset.w);b.onpointerleave=b.onblur=()=>light();});
for(const k in dots){const g=dots[k];g.onpointerenter=()=>light(k);g.onpointerleave=e=>{if(e.pointerType!=="touch")light();};
  g.onpointerdown=e=>{if(e.pointerType==="touch"){light(k);return;}g.setPointerCapture(e.pointerId);g.onpointermove=m=>{const p=new DOMPoint(m.clientX,m.clientY).matrixTransform(map.getScreenCTM().inverse());N[k][0]=Math.max(40,Math.min(720,p.x));N[k][1]=Math.max(30,Math.min(600,p.y));place();};g.onpointerup=()=>g.onpointermove=null;};}

/* one question at a time */
const qs=["What have I received through satsang that I could never have earned on my own?","What did I do today that I would not want the guru to see?","When did I last give up my way to keep the peace?","What one question about myself am I avoiding?","What would my face look like today if I remembered my prapti all day long?","Which disagreement could I end by saying “you may be right”?","Which good choice did I make today, and what helped me make it?"];
let qi=0; $("#nextQ").onclick=()=>{const q=$("#q");q.classList.add("go");setTimeout(()=>{q.textContent=qs[qi=(qi+1)%qs.length];q.classList.remove("go");},calm?0:280);};

/* the app's eight colours: lead field, deep field, and the light accent */
const pals=[["Maroon and gold","#74142A","#4E0C1B","#E5A13A"],["Burnt orange","#8A3A14","#5A230B","#F2AE72"],["Forest green","#17573A","#0D3825","#D9B65A"],["Ocean blue","#0F527F","#083552","#7CC3EC"],["Purple","#51308F","#331C60","#C3A6F7"],["Pink","#9C1B59","#650E38","#F7A8C9"],["Royal blue","#1B45B8","#102B78","#8FB8FF"],["Saffron","#A04012","#6B280A","#FFB45C"]];
pals.forEach(([n,a,d,b],i)=>{const x=document.createElement("button");x.innerHTML=`<i style="--a:${a};--b:${b}"></i>${n}`;x.setAttribute("aria-pressed",!i);
  x.onclick=()=>{const s=document.documentElement.style;s.setProperty("--lead",a);s.setProperty("--deep",d);s.setProperty("--sun",b);$("meta[name=theme-color]").content=a;$$("#pals button").forEach(y=>y.setAttribute("aria-pressed",y===x));};$("#pals").append(x);});

/* the app only runs on a Mac, so say so to everyone else */
if(!/Macintosh/.test(navigator.userAgent)||navigator.maxTouchPoints>1)$$("[data-need]").forEach(s=>s.textContent="It runs on a Mac with macOS 13.3 or later, so open this page there to install it.");
