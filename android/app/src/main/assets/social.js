(defaultMuted => {
  if (window !== top || window.reMediaState) return;
  const current = () => document.querySelector('video');
  const prepared = new WeakSet();
  function initialise(v) {
    if (!v || prepared.has(v)) return;
    prepared.add(v);
    v.muted = defaultMuted;
    v.controls = true;
    v.playsInline = true;
    v.play().catch(() => {});
  }
  document.addEventListener('loadedmetadata', e => {
    if (e.target === current()) initialise(e.target);
  }, true);
  window.reMediaMedia = current;
  window.reMediaMute = muted => {
    const v = current();
    if (v) v.muted = muted;
  };
  window.reMediaState = () => {
    const v = current();
    if (!v) return null;
    if (v.readyState > 0) initialise(v);
    return {title:document.title || location.hostname, position:Math.round(v.currentTime*1000),
      duration:Math.round(v.duration*1000),playing:!v.paused && !v.ended,
      ended:v.ended,muted:v.muted,rate:v.playbackRate};
  };
  initialise(current());
})(DEFAULT_MUTED);
