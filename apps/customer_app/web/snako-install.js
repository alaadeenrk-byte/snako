// One-click install of the Snako web app on a computer or phone (Chrome,
// Edge, Samsung Internet...). Opened with ?install=1 (from the /links page),
// it shows an Install card; browsers without install support (Safari,
// Firefox) get short steps instead. Nothing shows once the app is installed.
(function () {
  var standalone = window.matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
  if (standalone) return;
  var params = new URLSearchParams(location.search);
  var asked = params.get('install') === '1';
  var name = document.title || 'Snako';
  var ar = !/^en\b/i.test((navigator.languages && navigator.languages[0]) || navigator.language || 'ar');
  var ua = navigator.userAgent || '';
  var isMac = /Macintosh/.test(ua) && !(navigator.maxTouchPoints > 1);
  var isIos = /iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
  var isSafari = /Safari/.test(ua) && !/Chrome|Chromium|Edg|OPR/.test(ua);
  var T = ar ? {
    title: 'ثبّت ' + name + ' على جهازك',
    sub: 'يفتح في نافذته الخاصة مع أيقونة على جهازك، والإشعارات تعمل.',
    install: 'تثبيت', later: 'لاحقاً', done: 'تم التثبيت ✓ افتحه من أيقونته على جهازك.',
    safariMac: 'في Safari: من القائمة «ملف» اختر «إضافة إلى Dock».',
    ios: 'اضغط زر المشاركة ⬆️ ثم «إضافة إلى الشاشة الرئيسية».',
    other: 'افتح هذه الصفحة في Chrome أو Edge ثم اضغط «تثبيت» في شريط العنوان.'
  } : {
    title: 'Install ' + name + ' on this device',
    sub: 'It opens in its own window with an icon on your device, and notifications work.',
    install: 'Install', later: 'Later', done: 'Installed ✓ Open it from its icon on your device.',
    safariMac: 'In Safari: open the File menu and choose “Add to Dock”.',
    ios: 'Tap Share ⬆️, then “Add to Home Screen”.',
    other: 'Open this page in Chrome or Edge, then click Install in the address bar.'
  };
  var deferred = null, card = null;

  function show(withButton, text) {
    if (card) card.remove();
    card = document.createElement('div');
    card.setAttribute('role', 'dialog');
    card.dir = ar ? 'rtl' : 'ltr';
    card.style.cssText = 'position:fixed;z-index:2147483647;left:50%;bottom:20px;transform:translateX(-50%);' +
      'width:min(420px,calc(100vw - 24px));background:#1E1A1D;color:#FFF4E3;border-radius:18px;padding:16px 18px;' +
      'box-shadow:0 18px 50px rgba(0,0,0,.45);font:15px/1.5 Cairo,system-ui,sans-serif;';
    card.innerHTML = '<div style="display:flex;gap:12px;align-items:center">' +
      '<img src="icons/Icon-192.png" alt="" width="44" height="44" style="border-radius:12px;flex:0 0 44px">' +
      '<div style="flex:1;min-width:0"><b style="display:block;font-size:16px">' + T.title + '</b>' +
      '<span style="opacity:.8">' + (text || T.sub) + '</span></div></div>' +
      '<div style="display:flex;gap:8px;margin-top:12px;justify-content:flex-end">' +
      '<button data-a="later" style="font:inherit;font-weight:700;border:none;border-radius:999px;padding:9px 16px;background:rgba(255,244,227,.12);color:inherit;cursor:pointer">' + T.later + '</button>' +
      (withButton ? '<button data-a="install" style="font:inherit;font-weight:800;border:none;border-radius:999px;padding:9px 20px;background:#D9341C;color:#fff;cursor:pointer">' + T.install + '</button>' : '') +
      '</div>';
    card.addEventListener('click', function (e) {
      var a = e.target.getAttribute && e.target.getAttribute('data-a');
      if (a === 'later') { card.remove(); card = null; }
      if (a === 'install' && deferred) {
        deferred.prompt();
        deferred.userChoice.then(function (r) {
          deferred = null;
          if (r.outcome === 'accepted') show(false, T.done); else { card.remove(); card = null; }
        });
      }
    });
    document.body.appendChild(card);
  }

  window.addEventListener('beforeinstallprompt', function (e) {
    e.preventDefault();
    deferred = e;
    if (asked) show(true);
  });
  window.addEventListener('appinstalled', function () { show(false, T.done); });
  if (asked) {
    // No install prompt from this browser: explain how instead.
    setTimeout(function () {
      if (deferred || card) return;
      show(false, isIos ? T.ios : isMac && isSafari ? T.safariMac : T.other);
    }, 3500);
  }
})();
