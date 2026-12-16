"""Create a local inspection copy. No network, form submission or approval actions."""
import json
from pathlib import Path

folder = Path('assets/madani')
pages = json.loads((folder/'index.json').read_bytes())['pages']
# Only numeric geometry goes into the script.
geometry = [[int(w),int(h),[list(map(int,r)) for r in rows]]
            for w,h,_,rows in (pages[str(i)] for i in range(1,605))]
target = Path('build/madani-review.html')
target.parent.mkdir(exist_ok=True)
target.write_text("""<!doctype html>
<meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Madani 1405 · Internal review</title>
<style>
body{margin:0;background:#e8eee9;color:#133f35;text-align:center;font:16px system-ui}
header{padding:.6rem;background:#fff}button,input{font:inherit;padding:.35rem}
input{width:4em}button{background:#164f42;color:white;border:0;border-radius:.4rem}
figure{position:relative;margin:.5rem auto;background:#fff}
img{width:100%;display:block}figure button{position:absolute;padding:0;background:transparent;border-radius:0}
.grid button{box-shadow:inset 0 0 0 1px #037d8c80}
figure button:hover,figure .active{background:#f5bc3266}
output{display:block;min-height:1.6em}
</style>
<header><b>Madani 1405 · Pending review</b>
<button id="next">← Next</button> <input aria-label="Page" id="number" type="number" min="1" max="604"> / 604
<button id="prev">Previous →</button>
<label><input type="checkbox" id="grid">Show verse bounds</label></header>
<output aria-live="polite" id="info"></output>
<figure><img alt="Printed page"></figure>
<script>
const pages="""+json.dumps(geometry,separators=(',',':'))+""";
const el=id=>document.getElementById(id), paper=document.querySelector('figure');
function openPage(n){
 n=Math.max(1,Math.min(604,Math.trunc(n)||1));
 const [w,h,rows]=pages[n-1],img=paper.querySelector('img');
 el('number').value=n;el('next').disabled=n===604;el('prev').disabled=n===1;
 img.src='../assets/madani/'+n+'.png';img.alt='Page '+n;
 paper.style.width='min(98vw, '+(83*w/h)+'vh)';
 paper.replaceChildren(img);
 const key=r=>r[0]+':'+r[1];
 el('info').textContent=key(rows[0])+' – '+key(rows.at(-1));
 for(const row of rows){
  const [s,a,x,y,r,b]=row,btn=document.createElement('button');
  btn.title=key(row);btn.setAttribute('aria-label',btn.title);
  Object.assign(btn.style,{left:100*x/w+'%',top:100*y/h+'%',width:100*(r-x)/w+'%',height:100*(b-y)/h+'%'});
  btn.onclick=()=>{el('info').textContent='Selected '+btn.title;
   for(const item of paper.querySelectorAll('button'))item.classList.toggle('active',item.title===btn.title)};
  paper.append(btn);
 }
}
el('next').onclick=()=>openPage(+el('number').value+1);
el('prev').onclick=()=>openPage(+el('number').value-1);
el('number').onchange=e=>openPage(e.target.value);
el('grid').onchange=e=>paper.classList.toggle('grid',e.target.checked);
openPage(1);
</script>""",encoding='utf8')
print(target)
