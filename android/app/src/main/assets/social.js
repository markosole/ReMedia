(defaultMuted => {
  const tiktok = location.hostname.endsWith('tiktok.com');
  if (window.reMediaState) return;
  const player = tiktok && /^\/player\/v1\/\d+/.test(location.pathname);
  const inside = window !== top;
  if (inside && !player) return;
  const instagramWeb = !tiktok && !location.pathname.endsWith('/embed/');
  const website = !player && (tiktok || instagramWeb);
  const post = () => location.pathname.match(/^\/@([\w.]+)\/video\/(\d{15,22})\/?$/);
  function current() {
    if (instagramWeb) {
      if (!/^\/(?:[\w.]+\/)?(?:p|reels?|tv)\/[\w-]+\/?$/.test(location.pathname)) return null;
      return Array.from(document.querySelectorAll('video')).find(v => {
        const rect = v.getBoundingClientRect();
        return rect.width > innerWidth * .4 && rect.top < innerHeight / 2 && rect.bottom > innerHeight / 2;
      });
    }
    if (!tiktok || player) return document.querySelector('video');
    // Login animations and recommended posts also have video elements.
    const match = post();
    if (!match) return null;
    return document.querySelector('[id^="xgwrapper-"][id$="-' + match[2] + '"] video');
  }
  let prepared, speed = 1, creator = '', bootAttempts = 0;
  // Some sites restore their own audio preference after the first frame.
  // Respect the app setting until the user interacts with the player.
  let starting = true;
  document.addEventListener('pointerdown', () => { starting = false; },true);
  document.addEventListener('volumechange', event => {
    if (website && starting && defaultMuted && event.target === prepared && !prepared.muted)
      prepared.muted = true;
  },true);
  function setup() {
    const v = current();
    if (!creator && !tiktok && !website) {
      const link = document.querySelector('a.Username') || document.querySelector('a.Avatar');
      if (link) {
        const path = new URL(link.href).pathname.split('/');
        creator = path[1]==='stories' ? path[2] : path[1];
      }
    }
    if (!v) {
      if (!tiktok && !website && bootAttempts++ < 15) {
        const play = document.querySelector('.EmbedFrame [aria-label*="Play" i], .EmbedFrame [role="button"], .EmbedFrame button');
        if (play) play.click();
      }
      return;
    }
    if (v !== prepared) {
      prepared = v;
      v.muted = defaultMuted;
      v.playsInline = true;
      if (!website) v.controls = false;
      v.loop = true;
      if (!tiktok && !website) {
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

  // Keep the original stream attached to the website. Removing the
  // marker restores the website without reloading or seeking the clip.
  if (website) {
    window.reMediaFullscreen = enabled => {
      const v = current();
      if (!v) return;
      if (!document.getElementById('remedia-screen')) {
        const style = document.createElement('style');
        style.id = 'remedia-screen';
        style.textContent = `
          html:has(video[data-remedia]),body:has(video[data-remedia]) {
            overflow:hidden!important;background:black!important;
          }
          body:has(video[data-remedia]) * {visibility:hidden!important}
          body *:has(video[data-remedia]) {
            transform:none!important;filter:none!important;perspective:none!important;
            contain:none!important;clip-path:none!important;overflow:visible!important;
            will-change:auto!important;content-visibility:visible!important;
          }
          body video[data-remedia] {
            opacity:1!important;visibility:visible!important;position:fixed!important;inset:0!important;
            width:100vw!important;height:100vh!important;max-width:none!important;
            max-height:none!important;margin:0!important;padding:0!important;
            background:black!important;object-fit:contain!important;
            transform:none!important;z-index:2147483647!important;
          }`;
        document.head.append(style);
      }
      v.toggleAttribute('data-remedia', enabled);
    };
  }
  window.reMediaMedia = current;
  window.reMediaMute = muted => { starting = false; if (current()) current().muted=muted; };
  window.reMediaSpeed = rate => {
    if (![0.5,0.75,1,1.25,1.5,2].includes(rate)) return;
    speed=rate;
    if (current()) current().playbackRate = rate;
  };
  window.reMediaState = () => {
    setup();
    const v = current();
    if (!v) return null;
    if (website) {
      if (!v.videoWidth || v.readyState < 2) return null;
      if (tiktok) creator = post()[1];
    }
    return {focused:website && v.hasAttribute('data-remedia'),canFocus:website && window.CSS?.supports('selector(:has(video))'),
      title:creator ? '@'+creator : (tiktok?'TikTok':'Instagram'),creator,
      position:Math.round(v.currentTime*1000),duration:Math.round(v.duration*1000),
      playing:!v.paused && !v.ended, ended:v.ended, muted:v.muted, rate:v.playbackRate};
  };
  document.addEventListener('loadedmetadata',setup,true);
  if (inside) {
    const host = 'https://appassets.androidplatform.net';
    window.addEventListener('message',e=>{
      if (e.origin===host && e.source===parent && e.data?.type==='remedia-speed')
        window.reMediaSpeed(e.data.value);
    });
    setInterval(()=>{
      const state=window.reMediaState();
      if (state) parent.postMessage({type:'remedia-state',value:state},host);
    },300);
  }
})(DEFAULT_MUTED);
