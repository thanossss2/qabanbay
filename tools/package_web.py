#!/usr/bin/env python3
"""Package Godot's single-thread Web export as one offline-playable HTML file."""
import base64
import gzip
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WEB = ROOT / "build/web"
OUTPUT = ROOT / "build/Кабанбай — уровень 1.html"


def build():
    files = {}
    for name in ["index.wasm", "index.pck", "index.audio.worklet.js", "index.audio.position.worklet.js"]:
        files[name] = base64.b64encode(gzip.compress((WEB / name).read_bytes(), mtime=0)).decode()
    engine = (WEB / "index.js").read_text()
    for suffix in ["audio.worklet.js", "audio.position.worklet.js"]:
        engine = engine.replace(f"return `${{loadPath}}.{suffix}`;", f"return window.QABANBAY_BLOBS['index.{suffix}'];")
    html = '''<!DOCTYPE html>
<html lang="ru"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>Кабанбай — Первое испытание</title><link rel="icon" href="data:,">
<style>
*{box-sizing:border-box}html,body{margin:0;width:100%;height:100%;overflow:hidden;background:#071b25;color:#f4e6bf;font-family:system-ui,sans-serif}
#canvas{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:min(100vw,177.7778vh);height:min(100vh,56.25vw);outline:none;image-rendering:pixelated;touch-action:none}
#loader{position:absolute;inset:0;display:grid;place-content:center;text-align:center;padding:24px;background:radial-gradient(ellipse at top,#265766,#071b25 75%);z-index:2}
h1{font-size:clamp(36px,7vw,76px);letter-spacing:.08em;margin:0;color:#edc270}h2{font-weight:400;letter-spacing:.2em;font-size:18px}p{line-height:1.7;color:#d2d6c7;max-width:650px}
button{cursor:pointer;border:2px solid #c79c53;border-radius:4px;background:#16434c;color:#f4e6bf;padding:17px 28px;font:600 20px system-ui}button:hover{background:#28616a}button:disabled{opacity:.6;cursor:wait}
#status{white-space:pre-wrap;max-width:650px;font-size:15px;margin:18px auto 0}#fullscreen{position:absolute;bottom:10px;left:50%;transform:translateX(-50%);font-size:13px;padding:7px 12px;opacity:.8;z-index:1}
</style></head><body>
<canvas id="canvas" width="1280" height="720" tabindex="0" aria-label="Кабанбай — первый уровень"></canvas>
<button id="fullscreen" title="Полный экран">Полный экран</button>
<section id="loader"><div><h1>ҚАБАНБАЙ</h1><h2>ПЕРВОЕ ИСПЫТАНИЕ</h2><p>Зайсан. Начало пути батыра.<br>Спаси табун и одолей дикого кабана.</p><button id="launch">Играть</button><p>A / D или ← → — движение · Пробел — прыжок<br>J — копьё · K — рывок · Esc — пауза · M — звук</p><div id="status">Игра работает без интернета. Первый запуск займёт несколько секунд.</div></div></section>
<script>window.QABANBAY_PACKED=__FILES__;</script>
<script>__ENGINE__</script>
<script>
'use strict';
window.QABANBAY_BLOBS={};window.__gameLogs=[];window.__gameReady=false;
const status=document.getElementById('status'),launch=document.getElementById('launch');
document.getElementById('fullscreen').onclick=()=>document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen();
async function unpack(encoded){
 const raw=atob(encoded),bytes=new Uint8Array(raw.length);
 for(let i=0;i<raw.length;i++)bytes[i]=raw.charCodeAt(i);
 return await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
}
launch.onclick=async()=>{
 launch.disabled=true;status.textContent='Подготовка первого уровня…';
 try{
  if(typeof DecompressionStream==='undefined')throw Error('Нужен современный Chrome, Edge или Firefox.');
  const buffers={};
  for(const [name,encoded] of Object.entries(window.QABANBAY_PACKED)){
   buffers[name]=await unpack(encoded);
   window.QABANBAY_BLOBS[name]=URL.createObjectURL(new Blob([buffers[name]],{type:name.endsWith('.js')?'application/javascript':name.endsWith('.wasm')?'application/wasm':'application/octet-stream'}));
  }
  delete window.QABANBAY_PACKED;
  const originalFetch=window.fetch.bind(window);
  window.fetch=(resource,options)=>{
   const url=typeof resource==='string'?resource:resource instanceof URL?resource.href:resource.url;
   const name=url.split(/[?#]/)[0].split('/').pop();
   if(buffers[name])return Promise.resolve(new Response(buffers[name],{status:200,headers:{'Content-Type':name.endsWith('.wasm')?'application/wasm':'application/octet-stream','Content-Length':String(buffers[name].byteLength)}}));
   return originalFetch(resource,options);
  };
  const missing=Engine.getMissingFeatures({threads:false});
  if(missing.length)throw Error('Браузеру не хватает: '+missing.join(', '));
  const log=(...args)=>{window.__gameLogs.push(args.join(' '));if(window.__gameLogs.length>300)window.__gameLogs.shift();console.log(...args)};
  window.gameEngine=new Engine({executable:'index',mainPack:'index.pck',canvas:document.getElementById('canvas'),canvasResizePolicy:0,focusCanvas:true,ensureCrossOriginIsolationHeaders:false,args:new URLSearchParams(location.search).has('qa')?['--','--qa']:[],onPrint:log,onPrintError:(...args)=>{log(...args);console.error(...args)}});
  await window.gameEngine.startGame();
  document.getElementById('loader').remove();
  document.getElementById('canvas').focus();window.__gameReady=true;
 }catch(error){status.textContent='Не удалось запустить игру: '+error.message;console.error(error);}
};
</script></body></html>'''
    html = html.replace("__FILES__", json.dumps(files)).replace("__ENGINE__", engine.replace("</script", "<\\/script"))
    OUTPUT.write_text(html)
    print(f"Offline build: {OUTPUT} ({OUTPUT.stat().st_size:,} bytes)")


if __name__ == "__main__":
    build()
