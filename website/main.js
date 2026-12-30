/* Intercept landing site — small, dependency-free progressive enhancements. */
(function () {
  'use strict';
  window.interceptReady = true;

  var reduceMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // ---- Footer year ----
  var year = String(new Date().getFullYear());
  document.querySelectorAll('.year').forEach(function (el) { el.textContent = year; });

  // ---- Sticky nav border + mobile menu ----
  var nav = document.querySelector('.nav');
  if (nav) {
    var onScroll = function () { nav.classList.toggle('scrolled', window.scrollY > 8); };
    onScroll();
    window.addEventListener('scroll', onScroll, { passive: true });
  }

  var toggle = document.querySelector('.nav-toggle');
  var links = document.getElementById('nav-links');
  if (toggle && links) {
    var setOpen = function (open) {
      toggle.setAttribute('aria-expanded', String(open));
      links.classList.toggle('open', open);
    };
    toggle.addEventListener('click', function () {
      setOpen(toggle.getAttribute('aria-expanded') !== 'true');
    });
    links.addEventListener('click', function (e) {
      if (e.target.closest('a')) setOpen(false);
    });
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && toggle.getAttribute('aria-expanded') === 'true') {
        setOpen(false);
        toggle.focus();
      }
    });
  }

  // ---- "Coming soon" store buttons: keep focusable, don't jump ----
  document.querySelectorAll('.store-btn[aria-disabled="true"]').forEach(function (btn) {
    btn.addEventListener('click', function (e) {
      if (btn.getAttribute('href') === '#download' && location.hash === '#download') e.preventDefault();
    });
  });

  // ---- Scroll reveal ----
  var revealEls = document.querySelectorAll('.reveal');
  var fillWishlist = function () {
    document.querySelectorAll('.wishlist i[data-w]').forEach(function (bar) {
      bar.style.width = bar.getAttribute('data-w') + '%';
    });
  };

  if (reduceMotion || !('IntersectionObserver' in window)) {
    revealEls.forEach(function (el) { el.classList.add('in-view'); });
    fillWishlist();
  } else {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        entry.target.classList.add('in-view');
        if (entry.target.id === 'wishlist-card') fillWishlist();
        io.unobserve(entry.target);
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });
    revealEls.forEach(function (el) { io.observe(el); });
  }

  // ---- Live demo timer in the phone mockup ----
  // Starts at 3d 04:12:37 and ticks forward from page load.
  var timerEl = document.getElementById('demo-timer');
  var avoidedEl = document.getElementById('demo-avoided');
  var savedEl = document.getElementById('demo-saved');
  if (timerEl) {
    var startSeconds = 3 * 86400 + 4 * 3600 + 12 * 60 + 37;
    var loadedAt = Date.now();
    var perDay = 15;          // demo: cigarettes per day
    var pricePerCig = 0.52;   // demo: price per cigarette
    var pad = function (n) { return n < 10 ? '0' + n : String(n); };
    var render = function () {
      var s = startSeconds + Math.floor((Date.now() - loadedAt) / 1000);
      var d = Math.floor(s / 86400);
      var h = Math.floor((s % 86400) / 3600);
      var m = Math.floor((s % 3600) / 60);
      var sec = s % 60;
      timerEl.textContent = d + 'd ' + pad(h) + ':' + pad(m) + ':' + pad(sec);
      var avoided = Math.floor((s / 86400) * perDay);
      if (avoidedEl) avoidedEl.textContent = String(avoided);
      if (savedEl) savedEl.textContent = '\u20AC' + (avoided * pricePerCig).toFixed(2);
    };
    render();
    setInterval(render, 1000);
  }

  // ---- Breathing label synced to the 8s CSS animation ----
  var breathLabel = document.getElementById('breath-label');
  if (breathLabel && !reduceMotion) {
    var phases = [
      { t: 0, text: 'Breathe in' },
      { t: 3600, text: 'Hold' },
      { t: 4400, text: 'Breathe out slowly' }
    ];
    var cycleStart = performance.now();
    var tick = function (now) {
      var t = (now - cycleStart) % 8000;
      var current = phases[0].text;
      for (var i = 0; i < phases.length; i++) if (t >= phases[i].t) current = phases[i].text;
      if (breathLabel.textContent !== current) breathLabel.textContent = current;
      requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  } else if (breathLabel) {
    breathLabel.textContent = 'In for 4, out for 6';
  }
})();
