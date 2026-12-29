"""Package the untouched Cycles PNG pairs as a portable comparison lightbox."""
import base64
import json
from pathlib import Path
import struct
import sys

def pack(a, b):
    shots={}
    sizes=set()
    for shot in ('close','wide'):
        pair=[]
        for label in (a,b):
            data=Path(f'{label}-{shot}.png').read_bytes()
            assert data.startswith(b'\x89PNG\r\n\x1a\n')
            sizes.add(struct.unpack('>II',data[16:24]))
            pair.append('data:image/png;base64,'+base64.b64encode(data).decode())
        assert pair[0]!=pair[1]
        shots[shot]=pair
    assert len(sizes)==1
    width,height=sizes.pop()
    print('RESULT',width,height)
    return PAGE.replace('__DATA__',json.dumps(shots)).replace('__DIM__',f'{width} × {height}')

PAGE="""<!doctype html>
<html lang="zh-Hant">
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>愛丁頓觀測隊 · 林間試鏡</title>
<style>
*{box-sizing:border-box}
body{margin:0;color:#ebe6d5;background:#101916;font:16px/1.55 system-ui,sans-serif}
main{max-width:1440px;width:95%;margin:3vh auto}
header,nav,footer{display:flex;align-items:center;flex-wrap:wrap;gap:10px;justify-content:space-between}
header{margin-bottom:1.1em}h1{font:500 clamp(22px,3vw,35px)/1.4 Georgia,"Songti TC",serif;letter-spacing:.09em;margin:0}
small{color:#c8ad74;font:12px/2 monospace;letter-spacing:.18em}
button{font:inherit;color:#d5dfd6;border:1px solid #49524e;background:transparent;padding:.45em .84em;border-radius:5px;cursor:pointer}
button[aria-pressed=true],button:hover{background:#e4c995;color:#101916}
section{position:relative;isolation:isolate;border-radius:5px;overflow:hidden;--cut:50%;background:#071210;aspect-ratio:16/9}
figure{position:absolute;inset:0;margin:0}
img{display:block;width:100%;height:100%;object-fit:contain;user-select:none}
#left{clip-path:inset(0 calc(100% - var(--cut)) 0 0)}
.caption{position:absolute;top:12px;padding:.35em .72em;background:#0a1713d9;color:#fff5dc;border-radius:4px;font-size:14px}
#A{left:12px}#B{right:12px}
#split{position:absolute;inset:0 auto 0 var(--cut);border-left:2px solid #f7ecd7;pointer-events:none}
#split:after{content:'↔';position:absolute;left:0;top:50%;transform:translate(-50%,-50%);width:38px;height:38px;text-align:center;line-height:35px;border:1px solid #f7ecd7;background:#10201be6;border-radius:50%;font-size:21px}
input{position:absolute;inset:0;width:100%;height:100%;margin:0;opacity:0;cursor:ew-resize;touch-action:pan-y}
section:focus-within{outline:2px solid #e4c995}
section.pair{display:flex;aspect-ratio:auto;gap:4px}
.pair figure{position:relative;flex:1;min-width:0}
.pair #left{clip-path:none}
.pair #split,.pair input,section.single #split,section.single input{display:none}
.single #B,.single.right #A{display:none}.single.right #B{display:block}
footer{margin-top:14px;color:#afc1b4;font-size:14px}footer nav{justify-content:start}
p{margin:.6em 0;color:#9aaea3;font-size:14px}
@media(max-width:760px){section.pair{flex-direction:column}section.pair figure{width:100%;flex:auto;aspect-ratio:16/9}.pair #B{bottom:9px;top:auto}button{font-size:14px;padding:.45em .6em}nav{gap:6px}main{margin-top:14px}}
</style>
<main><header><div><small>PRÍNCIPE　 /　 MAY 1919</small>
<h1>愛丁頓觀測隊 · 林間試鏡</h1></div>
<nav><button id="close">人物特寫</button><button id="wide">雨林全景</button>
<button id="names" aria-pressed="false">揭曉作者</button></nav></header>
<section id="stage">
<figure id="right"><img id="imgB" draggable="false" alt="版本 B"></figure>
<figure id="left"><img id="imgA" draggable="false" alt="版本 A"></figure>
<div id="split"></div><div class="caption" id="A">A</div><div class="caption" id="B">B</div>
<input type="range" min="0" max="100" value="50" aria-label="左右比較分界">
</section>
<footer><nav><button id="wipe">拉動比較</button><button id="pair">並排</button>
<button id="onlyA">只看 A</button><button id="onlyB">只看 B</button></nav>
<span id="settings"></span></footer>
<p>拖曳畫面比較細節，或按 1、2 切換版本。兩版使用同一套攝影機、燈光與色彩設定，皆為 Blender 靜幀。</p>
</main>
<script>
const images=__DATA__, $=id=>document.getElementById(id);
const bar=document.querySelector('input'),stage=$('stage');
let named=false;
function select(ids,chosen){for(const id of ids) $(id).setAttribute('aria-pressed',String(id===chosen))}
function shot(k){
  [$('imgA').src,$('imgB').src]=images[k];
  select(['close','wide'],k);
  $('settings').textContent='Cycles　·　'+(k==='close'?'70 mm':'32 mm')+'　·　__DIM__';
}
function mode(k){
  stage.className=({pair:'pair',wipe:'',onlyA:'single',onlyB:'single right'})[k];
  $('left').style.order=k==='pair'?-1:0;
  stage.style.setProperty('--cut',(({onlyA:100,onlyB:0})[k]??bar.value)+'%');
  select(['wipe','pair','onlyA','onlyB'],k);
}
for(const k of ['wide','close']) $(k).onclick=()=>shot(k);
for(const k of ['wipe','pair','onlyA','onlyB']) $(k).onclick=()=>mode(k);
$('names').onclick=()=>{
  named=!named;
  $('names').textContent=named?'隱藏作者':'揭曉作者';
  $('names').setAttribute('aria-pressed',String(named));
  $('A').textContent=named?'A　Claude Opus 5.6':'A';
  $('B').textContent=named?'B　GPT-6.3-Astra':'B';
};
bar.oninput=()=>stage.style.setProperty('--cut',bar.value+'%');
document.addEventListener('keydown',e=>{if(e.key==='1')mode('onlyA');if(e.key==='2')mode('onlyB')});
shot('close');mode('wipe');
</script></html>"""

if __name__=='__main__':
    opus,astra,dest=sys.argv[1:]
    Path(dest).write_text(pack(opus,astra),encoding="utf-8")
