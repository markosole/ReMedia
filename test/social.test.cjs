const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const assets = __dirname + '/../android/app/src/main/assets/';
const script = fs.readFileSync(assets+'social.js','utf8');

function embed(tiktok) {
  const v = {paused:true,duration:20,playbackRate:1,currentTime:1,
    play() {this.paused=false;return Promise.resolve();}};
  const listeners={};
  const page=vm.createContext({
    DEFAULT_MUTED:true,URL,parent:{postMessage(){}},setInterval(){},
    location:{hostname:tiktok?'www.tiktok.com':'www.instagram.com',pathname:tiktok?'/player/v1/123':'/p/abc/embed/'},
    document:{
      querySelector:s=>s==='video'?v:{href:'https://www.instagram.com/creator/'},
      head:{append(){}},createElement:()=>({}),
      addEventListener:(event,fn)=>listeners[event]=fn,
    },
    addEventListener:(event,fn)=>listeners[event]=fn,
  });
  page.window=page;
  page.top=tiktok?page.parent:page;
  vm.runInContext(script,page);
  return {page,v,listeners};
}

test('Instagram starts muted and loops without resuming after a tap to pause',()=>{
  const {page,v}=embed(false);
  const state=page.reMediaState();
  assert.equal(state.creator,'creator');
  assert.ok(state.playing && state.muted && v.loop);
  page.reMediaSpeed(1.5);
  v.paused=true;
  page.reMediaMute(false);
  assert.equal(page.reMediaState().playing,false);
  assert.equal(v.playbackRate,1.5);
  assert.equal(v.muted,false);
});
test('TikTok speed accepts only playback options from the local parent frame',()=>{
  const {page,v,listeners}=embed(true);
  page.reMediaState();
  const event={origin:'https://example.com',source:page.parent,data:{type:'remedia-speed',value:2}};
  listeners.message(event);
  assert.equal(v.playbackRate,1);
  event.origin='https://appassets.androidplatform.net';
  listeners.message(event);
  assert.equal(v.playbackRate,2);
  event.data.value=8;
  listeners.message(event);
  assert.equal(v.playbackRate,2);
  assert.ok(v.loop);
});
