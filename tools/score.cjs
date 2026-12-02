// Render the original five chapter loops and mounted foley offline.
const fs = require('node:fs');
const path = require('node:path');
const folder = path.join(__dirname, '../art/audio/trail');
fs.mkdirSync(folder, {recursive:true});
const rate = 22050, tau = 2*Math.PI;
let seed = 714;
function noise(){seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed/2147483648-1}
function save(name, data){
 const pcm=Buffer.alloc(44+data.length*2);
 pcm.write('RIFF'); pcm.writeUInt32LE(pcm.length-8,4);pcm.write('WAVEfmt ',8);
 pcm.writeUInt32LE(16,16);pcm.writeUInt16LE(1,20);pcm.writeUInt16LE(1,22);
 pcm.writeUInt32LE(rate,24);pcm.writeUInt32LE(rate*2,28);pcm.writeUInt16LE(2,32);
 pcm.writeUInt16LE(16,34);pcm.write('data',36);pcm.writeUInt32LE(pcm.length-44,40);
 for(let i=0;i<data.length;i++)pcm.writeInt16LE(Math.round(Math.tanh(data[i])*29500),44+2*i);
 fs.writeFileSync(path.join(folder,name+'.wav'),pcm);
}
// A double-course dombra-inspired arrangement. Each phrase leaves space for the
// lower open string to answer; lighter upstrokes reverse the order of the strings.
const arrangements = [
 {bpm:88, tonic:55, pulse:[3,3,2], line:[0,2,5,4,2,0,2,5,7,5,4,2,0,2,0,null]},
 {bpm:112,tonic:57, pulse:[2,2,2,2], line:[0,5,7,5,2,0,2,3,5,7,10,7,5,3,2,0]},
 {bpm:98, tonic:55, pulse:[3,2,3], line:[7,null,5,3,2,3,5,7,10,7,null,5,3,2,0,null]},
 {bpm:122,tonic:54, pulse:[2,3,3], line:[0,0,5,7,5,3,2,0,3,5,7,10,7,5,3,2]},
 {bpm:94, tonic:55, pulse:[3,3,2], line:[12,10,7,5,7,null,5,3,2,0,3,5,3,2,0,null]}
];

function recordChapter({bpm,tonic,pulse,line}, chapter) {
 const beat = 60/bpm;
 const mix = new Float32Array(Math.round(beat*48*rate));
 function add(offset, index, value) {
  mix[(offset+index)%mix.length] += value;
 }
 function string(start, note, strength, muted=false) {
  const freq = 440*2**((note-69)/12);
  const delay = Math.max(3,Math.round(rate/freq-0.5));
  const ring = new Float32Array(delay);
  const pick = 0.19;
  for(let i=0;i<delay;i++) {
   const x=i/delay;
   ring[i]=(x<pick ? x/pick : (1-x)/(1-pick))-0.5 + noise()*0.14;
  }
  let previous=0, body=0, cursor=0;
  const startIndex=Math.round(start*rate);
  const duration=muted ? 0.31 : 1.22;
  for(let i=0;i<duration*rate;i++){
   const sample=ring[cursor];
   ring[cursor]=0.5*(previous+sample)*(muted ? 0.971 : 0.992);
   previous=sample;
   cursor=(cursor+1)%delay;
   const t=i/rate;
   body+=0.14*(sample-body);
   const resonator=0.065*Math.sin(tau*177*t)*Math.exp(-t*27)+0.035*Math.sin(tau*338*t)*Math.exp(-t*35);
   const v=strength*(sample*0.83+body*0.55+resonator)*Math.min(1,i/16)*Math.min(1,(duration-t)*28);
   add(startIndex,i,v);
   add(startIndex+1731,i,v*0.075);
  }
 }
 function bowed(start, midi, beats) {
  const duration=beats*beat, hz=440*2**((midi-69)/12);
  const offset=Math.round(start*rate);
  let phase=0;
  for(let i=0;i<duration*rate;i++) {
   const t=i/rate;
   phase+=tau*hz*(1+0.0028*Math.sin(t*29))/rate;
   const bow=Math.sin(phase)+0.32*Math.sin(2*phase)+0.23*Math.sin(3*phase)+0.12*Math.sin(5*phase);
   add(offset,i,0.066*bow*Math.sin(Math.PI*t/duration)**0.7);
  }
 }
 for(let bar=0;bar<12;bar++) {
  const answer=bar%4>=2;
  for(let tick=0;tick<8;tick++){
   const slot=(bar%2)*8+tick;
   const note=line[slot];
   const time=(bar*4+tick*0.5)*beat;
   if(note===null) continue;
   const lift=bar>=4 && bar<8 && tick>=4 ? 5 : 0;
   const accent=tick===0 || tick===pulse[0] || tick===pulse[0]+pulse[1];
   if(accent) string(time+(tick%2 ? 0.018 : 0),tonic-5,0.49,tick!==0);
   if(tick===6 && answer) string(time,tonic+note+lift+2,0.32,true);
   string(time+(tick===6 && answer ? 0.064 : accent && tick%2===0 ? 0.016 : 0),tonic+note+lift,accent?0.85:0.61,tick%4===3);
   if(chapter>0 && tick===7 && bar%3===1) string(time+0.24*beat,tonic+note,0.42,true);
  }
  if(bar%4===0 || (chapter>1 && bar%4===2)) bowed(bar*4*beat,tonic-12+(bar%4===2?5:0),3.6);
 }
 save('chapter-'+(chapter+1),mix);
}
arrangements.forEach(recordChapter);

// Preserve the independent deterministic foley bank when changing the score.
seed=2465689314;
for(let variant=0;variant<2;variant++){
 const data=new Float32Array(rate*.39|0);
 for(const [onset,strength] of [[0,.71],[.079,.92],[.19,.56]]){
  let low=0;
  for(let i=0;i<rate*.18;i++){
   const t=i/rate;low+=.27*(noise()-low);
   data[Math.round(onset*rate)+i]+=strength*(.75*Math.sin(tau*(89+variant*9)*t+2*(1-Math.exp(-40*t)))*Math.exp(-34*t)+.36*Math.sin(tau*530*t)*Math.exp(-98*t)+.7*low*Math.exp(-62*t))*Math.min(1,t*1300);
  }
 }
 save('hooves-'+variant,data);
}
const call=new Float32Array(rate*1.55|0);
let phase=0,air=0;
for(let i=0;i<call.length;i++){
 const t=i/rate,p=i/call.length;air+=.33*(noise()-air);
 phase+=tau*(225+315*Math.sin(Math.PI*p)**1.6+27*Math.sin(t*38))/rate;
 const flutter=.5+.5*Math.cos(42*t+5*t*t);
 const voice=.45*Math.sin(phase)+.28*Math.sin(phase*2)+.16*Math.sin(phase*3)+.09*Math.sin(phase*5);
 call[i]=(voice*(1-p*.77)*(1-p*(1-flutter))+.42*air*(.22+p*flutter))*Math.sin(Math.PI*p)**.72;
}
save('horse-call',call);
