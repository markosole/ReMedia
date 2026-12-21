const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const script = fs.readFileSync(__dirname+'/../android/app/src/main/assets/player.js','utf8');

function page(muted=true){
  class Media {}
  const video = Object.assign(new Media(),{duration:900,currentTime:450,readyState:4});
  const listeners = {};
  const ctx = vm.createContext({
    HTMLMediaElement:Media, URL, location:{href:'https://m.youtube.com/watch?v=aqz-KE-bpKQ'},
    navigator:{}, Response:class {}, DEFAULT_MUTED:muted,
    document:{title:'Test',
      addEventListener:(key,handler)=>listeners[key]=handler,
      getElementById:()=>null,
      querySelector:selector=>selector.startsWith('video') ? video : null
    }
  });
  ctx.window=ctx.top=ctx;
  vm.runInContext(script,ctx);
  return {ctx,video,listeners};
}
test('Removes pre-roll on initial load and mid-roll on subsequent player response',()=>{
  const {ctx}=page();
  vm.runInContext(`
    window.ytInitialPlayerResponse={adPlacements:[{type:'AD_PLACEMENT_KIND_START',slot:'PRE_ROLL'}],videoDetails:{title:'Film'}};
    window.next=JSON.parse('{"playerResponse":{"adSlots":[{"slot":"MIDROLL"}],"streamingData":{}}}');
  `,ctx);
  assert.equal(ctx.ytInitialPlayerResponse.adPlacements,undefined);
  assert.equal(ctx.ytInitialPlayerResponse.videoDetails.title,'Film');
  assert.equal(ctx.next.playerResponse.adSlots,undefined);
  assert.ok(ctx.next.playerResponse.streamingData);
  assert.equal(ctx.reMediaState().counts.pre,1);
  assert.equal(ctx.reMediaState().counts.mid,1);
});
test('Retries late-loading ad media and leaves normal playback alone',()=>{
  const {ctx,video}=page();
  ctx.reMediaState();
  assert.equal(video.currentTime,450);
  const ad={currentTime:0,duration:NaN,readyState:0};
  ctx.document.querySelector=s=>s.startsWith('video')?video:{querySelector:q=>q==='video'?ad:null};
  ctx.reMediaState();
  assert.equal(ad.currentTime,0);
  ad.duration=30; ad.readyState=1;
  ctx.reMediaState();
  assert.equal(ad.currentTime,30);
  assert.equal(video.currentTime,450);
});
for (const muted of [true,false]) test('Initial mute '+muted+' preserves later user changes',()=>{
  const {video,listeners}=page(muted);
  listeners.playing({target:video,type:'playing'});
  assert.equal(video.muted,muted);
  video.muted=!muted;
  listeners.playing({target:video,type:'playing'});
  assert.equal(video.muted,!muted);
});
test('Classifies timed placements without treating every player ad as a pre-roll',()=>{
  const {ctx}=page();
  ctx.ytInitialPlayerResponse={adPlacements:[
    {adPlacementRenderer:{config:{adPlacementConfig:{kind:'AD_PLACEMENT_KIND_START'}}}},
    {adPlacementRenderer:{config:{adPlacementConfig:{kind:'AD_PLACEMENT_KIND_MILLISECONDS',
      adTimeOffset:{offsetStartMilliseconds:'180000'}}}}},
  ],playerAds:[{adBreakServiceRenderer:{}}]};
  const counts=ctx.reMediaState().counts;
  assert.equal(counts.pre,1);
  assert.equal(counts.mid,1);
  assert.equal(counts.other,1);
  assert.equal(counts.breaks[0],180000);
  assert.equal(ctx.ytInitialPlayerResponse.playerAds,undefined);
});

test('Shorts controls follow playback and ignore a preloaded neighbour',()=>{
  const {ctx,video,listeners}=page();
  ctx.location.pathname='/shorts/k5Z7sFwFF7Q';
  ctx.location.href='https://m.youtube.com'+ctx.location.pathname;
  ctx.innerHeight=640;
  video.paused=false;
  video.getBoundingClientRect=()=>({width:320,top:0,bottom:640});
  const other={paused:true,getBoundingClientRect:()=>({width:320,top:-640,bottom:0})};
  ctx.document.querySelectorAll=()=>[other,video];
  assert.equal(ctx.reMediaMedia(),video);
  listeners.playing({target:video,type:'playing'});
  assert.equal(video.muted,true);
  video.paused=true;
  assert.equal(ctx.reMediaMedia(),video);
  other.paused=false;
  assert.equal(ctx.reMediaMedia(),other);
});
