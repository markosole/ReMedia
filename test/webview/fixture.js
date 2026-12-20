window.ytInitialPlayerResponse = {
  videoDetails:{title:'Main content'},
  adPlacements:[{adPlacementRenderer:{config:{adPlacementConfig:{kind:'AD_PLACEMENT_KIND_START'}}}}]
};
const next = JSON.parse(JSON.stringify({
  playerResponse:{streamingData:{formats:[1]},adSlots:[{adSlotRenderer:{adSlotMetadata:{slotType:'MID_ROLL'}}}]}
}));
const {counts} = window.reMediaState();
const passed = counts.pre===1 && counts.mid===1 && !ytInitialPlayerResponse.adPlacements &&
  !next.playerResponse.adSlots && ytInitialPlayerResponse.videoDetails.title==='Main content' &&
  next.playerResponse.streamingData.formats.length===1;
window.result = (passed?'PASS ':'FAIL ') + JSON.stringify(counts);
