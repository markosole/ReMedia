const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const assets = __dirname + '/../android/app/src/main/assets/';
const script = fs.readFileSync(assets+'social.js','utf8');

function player(tiktok, inside=false, path) {
  const v = {hasAttribute(name){return this[name]===true;},
    toggleAttribute(name,value){this[name]=value;},paused:true,duration:20,playbackRate:1,currentTime:1,
    play() {this.paused=false;return Promise.resolve();}};
  const id='6718335390845095173';
  const selector='[id^="xgwrapper-"][id$="-'+id+'"] video';
  v.videoWidth=720;
  v.readyState=3;
  const page=vm.createContext({
    DEFAULT_MUTED:true,URL,parent:{postMessage(){}},setInterval(){},
    location:{hostname:tiktok?'www.tiktok.com':'www.instagram.com',pathname:path || (tiktok?'/@scout2015/video/'+id:'/p/abc/embed/')},
    document:{
      querySelector:s=>tiktok?(s===selector?v:null):s==='video'?v:{href:'https://www.instagram.com/creator/'},
      getElementById:()=>null,head:{append(){}},createElement:()=>({}),
      addEventListener(type,fn){this[type]=fn;},
    },
    addEventListener:()=>{},
  });
  page.window=page;
  page.top=inside?page.parent:page;
  vm.runInContext(script,page);
  return {page,v};
}

test('Instagram starts muted and loops without resuming after a tap to pause',()=>{
  const {page,v}=player(false);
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
test('TikTok tracks the requested post and ignores animations and recommendations',()=>{
  const {page,v}=player(true);
  assert.equal(page.reMediaState().creator,'scout2015');
  assert.ok(v.loop && v.muted && !v.paused);
  page.reMediaSpeed(1.5);
  page.reMediaSpeed(8);
  page.reMediaFullscreen(true);
  assert.equal(page.reMediaState().focused,true);
  page.reMediaFullscreen(false);
  assert.equal(page.reMediaState().focused,false);
  assert.equal(v.playbackRate,1.5);
  v.paused=true;
  assert.equal(page.reMediaState().playing,false);
  page.location.pathname='/@other/video/1234567890123456789';
  assert.equal(page.reMediaState(),null);
  page.location.pathname='/login';
  page.document.querySelector=()=>v;
  assert.equal(page.reMediaState(),null);
});

test('TikTok waits for a decoded frame and ignores subframes',()=>{
  const {page,v}=player(true);
  v.readyState=1;
  assert.equal(page.reMediaState(),null);
  assert.equal(player(true,true).page.reMediaState,undefined);
});

test('TikTok embed controls the player directly',()=>{
  const {page,v}=player(true,true,'/player/v1/7720253864842186014');
  page.document.querySelector=s=>s==='video'?v:null;
  assert.equal(page.reMediaState().playing,true);
  assert.ok(v.loop && v.muted && !v.controls);
  assert.equal(page.reMediaFullscreen,undefined);
});

test('Instagram website leaves the page visible and ignores login pages',()=>{
  const {page,v}=player(false,false,'/p/Dbdvl-LPCI2/');
  page.innerWidth=360;
  page.innerHeight=720;
  v.getBoundingClientRect=()=>({width:360,top:0,bottom:720});
  page.document.querySelectorAll=()=>[v];
  page.document.head.append=()=>assert.fail('Unexpected full screen');
  assert.equal(page.reMediaState().playing,true);
  assert.equal(v.controls,undefined);
  page.location.pathname='/accounts/login/';
  assert.equal(page.reMediaState(),null);
});

test('Website startup cannot override muted playback before the user unmutes',()=>{
  const {page,v}=player(true);
  page.reMediaState();
  v.muted=false;
  page.document.volumechange({target:v});
  assert.equal(v.muted,true);
  page.reMediaMute(false);
  page.document.volumechange({target:v});
  assert.equal(v.muted,false);
});
