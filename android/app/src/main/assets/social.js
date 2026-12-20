(defaultMuted => {
  const tiktok = location.hostname.endsWith('tiktok.com');
  const inside = window !== top;
  if (window.reMediaState || (inside && !tiktok)) return;
  if (tiktok && !location.pathname.startsWith('/player/')) return;
  const host = 'https://appassets.androidplatform.net';
  const current = () => document.querySelector('video');
  let prepared, speed = 1, creator = '', bootAttempts = 0;
  function setup() {
    const v = current();
    if (!creator && !tiktok) {
      const link = document.querySelector('a.Username, a.Avatar');
      if (link) creator = new URL(link.href).pathname.split('/')[1];
    }
    if (!v) {
      if (!tiktok && bootAttempts++ < 15) {
        const play = document.querySelector('.EmbedFrame [aria-label*="Play" i], .EmbedFrame [role="button"], .EmbedFrame button');
        if (play) play.click();
      }
      return;
    }
    if (v !== prepared) {
      prepared = v;
      v.muted = defaultMuted;
      v.playsInline = true;
      v.controls = false;
      v.loop = true;
      if (!tiktok) {
        // Keep the original media element attached so the embed can supply its stream.
        const style = document.createElement('style');
        style.textContent = 'html,body{background:black!important;overflow:hidden!important} body *{visibility:hidden!important} body video{visibility:visible!important;position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;object-fit:contain!important;z-index:2147483647!important;transform:none!important}';
        document.head.append(style);
        for (let p=v.parentElement;p && p!==document.body;p=p.parentElement) {
          for (const prop of ['transform','filter','perspective','contain','clip-path']) p.style.setProperty(prop,'none','important');
          p.style.setProperty('overflow','visible','important');
        }
      }
      v.play().catch(()=>{});
    }
    v.loop = true;
    if (v.playbackRate !== speed) v.playbackRate = speed;
  }

  window.reMediaMedia = current;
  window.reMediaMute = muted => { if (current()) current().muted=muted; };
  window.reMediaSpeed = rate => {
    if (![0.5,0.75,1,1.25,1.5,2].includes(rate)) return;
    speed=rate;
    if (current()) current().playbackRate = rate;
  };
  window.reMediaState = () => {
    setup();
    const v = current();
    if (!v) return null;
    return {title:creator ? '@'+creator : (tiktok?'TikTok':'Instagram'),creator,
      position:Math.round(v.currentTime*1000),duration:Math.round(v.duration*1000),
      playing:!v.paused && !v.ended, ended:v.ended, muted:v.muted, rate:v.playbackRate};
  };
  document.addEventListener('loadedmetadata',setup,true);
  if (inside) {
    window.addEventListener('message',e=>{
      if (e.origin!==host || e.source!==parent) return;
      if (e.data?.type==='remedia-speed') window.reMediaSpeed(e.data.value);
    });
    setInterval(()=>{
      const state=window.reMediaState();
      if (state) parent.postMessage({type:'remedia-state',value:state},host);
    },300);
  }
})(DEFAULT_MUTED);
