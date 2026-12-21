(defaultMuted => {
  if (window !== top || window.reMediaState) return;
  const counts = {pre:0, mid:0, other:0, skipped:0, kinds:{}, breaks:[]};
  const parse = JSON.parse;
  function clean(response) {
    if (!response || typeof response !== 'object') return response;
    for (const key of ['adPlacements','playerAds','adSlots']) {
      const entries = response[key];
      if (!Array.isArray(entries)) continue;
      for (const item of entries) {
        const description = JSON.stringify(item);
        const config = item?.adPlacementRenderer?.config?.adPlacementConfig;
        const kind = config?.kind || item?.adSlotRenderer?.adSlotMetadata?.slotType ||
          (key==='playerAds' && item && Object.keys(item)[0]) || key;
        if (/^[A-Z_a-z]{1,70}$/.test(kind)) counts.kinds[kind] = (counts.kinds[kind]||0)+1;
        const start = Number(config?.adTimeOffset?.offsetStartMilliseconds);
        if (start>0 && counts.breaks.length < 50) counts.breaks.push(start);
        if (/MID_ROLL|MIDROLL/.test(description) || (kind==='AD_PLACEMENT_KIND_MILLISECONDS' && start>0)) counts.mid++;
        else if (/PRE_ROLL|PREROLL/.test(description) || kind==='AD_PLACEMENT_KIND_START' || start===0) counts.pre++;
        else counts.other++;
      }
      delete response[key];
    }
    if (response.playerResponse) clean(response.playerResponse);
    if (Array.isArray(response)) response.forEach(part => {
      if (part?.playerResponse) clean(part.playerResponse);
    });
    return response;
  }

  let initial = clean(window.ytInitialPlayerResponse);
  Object.defineProperty(window,'ytInitialPlayerResponse',{
    configurable:true, get:()=>initial, set:value=>{initial=clean(value);}
  });
  JSON.parse = function (text, reviver) {
    const data = parse.call(this,text,reviver);
    return typeof text === 'string' && /"(adPlacements|playerAds|adSlots)"/.test(text)
      ? clean(data) : data;
  };
  const decode = Response.prototype.json;
  Response.prototype.json = function () { return decode.call(this).then(clean); };

  function current() {
    if (location.pathname?.startsWith('/shorts/')) {
      const videos = Array.from(document.querySelectorAll('video'));
      const active = videos.find(v => !v.paused && !v.ended);
      if (active) return active;
      return videos.find(v => {
        const rect = v.getBoundingClientRect();
        return rect.width && rect.top < innerHeight / 2 && rect.bottom > innerHeight / 2;
      }) || null;
    }
    return document.querySelector('video.html5-main-video') ||
      document.querySelector('video:not([src=""])') || document.querySelector('audio');
  }
  let lastVideo, lastId, applied = false;
  function setDefault(event) {
    const video = event.target;
    if (!(video instanceof HTMLMediaElement) || video !== current()) return;
    const id = new URL(location.href).searchParams.get('v') || location.pathname;
    if (lastVideo !== video || id !== lastId) {
      lastVideo = video;
      lastId = id;
      applied = false;
    }
    if (!applied) {
      video.muted = defaultMuted;
      if (event.type === 'playing') {
        applied = true;
        const player = document.getElementById('movie_player');
        if (defaultMuted) player?.mute?.();
        else player?.unMute?.();
        video.muted = defaultMuted;
      }
    }
  }
  for (const event of ['loadstart','play','playing']) document.addEventListener(event,setDefault,true);

  // The media service keeps playback active while another app is visible.
  for (const key of ['hidden','webkitHidden']) Object.defineProperty(document,key,{get:()=>false});
  Object.defineProperty(document,'visibilityState',{get:()=>'visible'});

  let activeAd = false;
  function filter() {
    const player = document.querySelector('.ad-showing,.ad-interrupting');
    if (!player) { activeAd=false; return; }
    const ad = player.querySelector('video');
    if (!activeAd) { counts.skipped++; activeAd = true; }
    const skip = player.querySelector('.ytp-skip-ad-button,.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-skip-ad-button-modern');
    if (skip && !skip.disabled && skip.getClientRects().length) skip.click();
    else if (ad && !ad.ended && Number.isFinite(ad.duration) && ad.duration>0 &&
             ad.currentTime < ad.duration && ad.readyState >= 1) ad.currentTime = ad.duration;
  }
  function install() {
    const style = document.createElement('style');
    style.textContent = 'ytm-ad-slot-renderer,ytm-promoted-sparkles-web-renderer,ytm-companion-slot-renderer,ytd-ad-slot-renderer,.ytp-ad-overlay-container,#player-ads,ytm-mealbar-promo-renderer,ytmusic-mealbar-promo-renderer {display:none!important}';
    document.head.append(style);
    new MutationObserver(filter).observe(document.body,{subtree:true,childList:true,attributes:true,attributeFilter:['class']});
    document.addEventListener('loadedmetadata',filter,true);
    filter();
  }
  if (document.body) install();
  else document.addEventListener('DOMContentLoaded',install,{once:true});
  window.reMediaMedia = current;
  window.reMediaMute = muted => {
    const v = current();
    if (!v) return;
    const player = document.getElementById('movie_player');
    if (muted) player?.mute?.();
    else player?.unMute?.();
    v.muted = muted;
  };
  window.reMediaState = () => {
    filter();
    const v = current();
    if (!v) return null;
    return {title:(navigator.mediaSession?.metadata?.title || document.title).replace(/ (?:-|[|]) YouTube( Music)?$/,''),
      position:Math.round(v.currentTime*1000),duration:Math.round(v.duration*1000),
      playing:!v.paused && !v.ended,ended:v.ended,muted:v.muted,rate:v.playbackRate,counts};
  };
})(DEFAULT_MUTED);
