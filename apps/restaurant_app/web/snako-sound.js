// Plays the Snako alert sound inside the page, so Snako alerts never sound
// like any other app. Browsers only allow sound after the user has touched
// the page once, so the first tap or key press unlocks it for the session.
(function () {
  var audio = new Audio('/notification-sound.mp3');
  audio.preload = 'auto';
  var unlocked = false;
  var lastPlayed = 0;

  function unlock() {
    if (unlocked) return;
    audio.muted = true;
    var attempt = audio.play();
    if (attempt && attempt.then) {
      attempt.then(function () {
        audio.pause();
        audio.currentTime = 0;
        audio.muted = false;
        unlocked = true;
      }).catch(function () { audio.muted = false; });
    }
  }
  ['pointerdown', 'touchstart', 'keydown'].forEach(function (name) {
    document.addEventListener(name, unlock, {capture: true, passive: true});
  });

  // Resolves true when the sound actually played. Repeats within 3 seconds
  // count as played, so one alert never rings twice.
  window.snakoPlayAlertSound = function () {
    var now = Date.now();
    if (now - lastPlayed < 3000) return Promise.resolve(true);
    try {
      audio.muted = false;
      audio.currentTime = 0;
      var attempt = audio.play();
      if (!attempt || !attempt.then) { lastPlayed = now; return Promise.resolve(true); }
      return attempt.then(function () { lastPlayed = now; unlocked = true; return true; })
        .catch(function () { return false; });
    } catch (error) {
      return Promise.resolve(false);
    }
  };
  window.snakoSoundUnlocked = function () { return unlocked; };

  // While the in-app order alarm is ringing every 30 seconds, push alerts
  // for the same orders don't ring again on top of it.
  window.snakoAlarmActive = false;

  // The push worker asks an open page to play the sound. When the page
  // answers that it did, the system notification is shown silently.
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.addEventListener('message', function (event) {
      var data = event.data || {};
      if (data.type !== 'snako-alert') return;
      var port = event.ports && event.ports[0];
      var reply = function (played) { if (port) port.postMessage({played: played}); };
      if (window.snakoAlarmActive && data.isOrder) { reply(true); return; }
      window.snakoPlayAlertSound().then(reply);
    });
  }
})();
