import Foundation

/// Injected into every main-frame page at documentEnd. Implements pick mode
/// (devtools-style hover overlay + click-to-select), unique selector
/// computation, style capture, and the Plumb-managed <style> sheet.
let plumbPickScript = #"""
(function () {
  'use strict';
  if (window.__plumb) { return; }

  var PROPS = [
    'display', 'position', 'width', 'height',
    'margin-top', 'margin-right', 'margin-bottom', 'margin-left',
    'padding-top', 'padding-right', 'padding-bottom', 'padding-left',
    'gap', 'row-gap', 'column-gap',
    'flex-direction', 'flex-wrap', 'justify-content', 'align-items',
    'flex-grow', 'flex-shrink', 'flex-basis',
    'font-family', 'font-size', 'font-weight', 'line-height', 'letter-spacing',
    'color', 'text-align',
    'background-color',
    'border-top-width', 'border-top-style', 'border-top-color',
    'border-top-left-radius', 'box-shadow', 'opacity'
  ];

  var picking = false;
  var hoverEl = null;
  var selectedEl = null;
  var overlay = null, mBox = null, pBox = null, cBox = null, selBox = null, label = null;

  function ensureOverlay() {
    if (overlay && overlay.isConnected) { return; }
    overlay = document.createElement('div');
    overlay.id = '__plumb_overlay';
    overlay.setAttribute('style',
      'position:fixed;left:0;top:0;width:0;height:0;pointer-events:none;z-index:2147483647;');
    function box(bg) {
      var d = document.createElement('div');
      d.setAttribute('style', 'position:fixed;pointer-events:none;display:none;background:' + bg + ';');
      overlay.appendChild(d);
      return d;
    }
    mBox = box('rgba(246,178,107,0.40)');   // margin: orange
    pBox = box('rgba(147,196,125,0.40)');   // border+padding: green
    cBox = box('rgba(111,168,220,0.50)');   // content: blue
    selBox = document.createElement('div');
    selBox.setAttribute('style',
      'position:fixed;pointer-events:none;display:none;border:1.5px solid #007aff;border-radius:2px;box-shadow:0 0 0 1px rgba(255,255,255,0.6);');
    overlay.appendChild(selBox);
    label = document.createElement('div');
    label.setAttribute('style',
      'position:fixed;pointer-events:none;display:none;background:#1c2536;color:#e8ecf4;' +
      'font:11px/1.4 -apple-system,Menlo,monospace;padding:3px 7px;border-radius:4px;' +
      'white-space:nowrap;box-shadow:0 2px 8px rgba(0,0,0,0.35);');
    overlay.appendChild(label);
    document.documentElement.appendChild(overlay);
  }

  function num(cs, name) { return parseFloat(cs.getPropertyValue(name)) || 0; }

  function place(d, x, y, w, h) {
    d.style.left = x + 'px';
    d.style.top = y + 'px';
    d.style.width = Math.max(0, w) + 'px';
    d.style.height = Math.max(0, h) + 'px';
    d.style.display = 'block';
  }

  function hideHover() {
    if (!overlay) { return; }
    mBox.style.display = 'none';
    pBox.style.display = 'none';
    cBox.style.display = 'none';
    label.style.display = 'none';
  }

  function showHover(el) {
    ensureOverlay();
    if (!el || el.nodeType !== 1 || el === document.documentElement) { hideHover(); return; }
    var r = el.getBoundingClientRect();
    var cs = getComputedStyle(el);
    var mt = num(cs, 'margin-top'), mr = num(cs, 'margin-right'),
        mb = num(cs, 'margin-bottom'), ml = num(cs, 'margin-left');
    var bt = num(cs, 'border-top-width'), br = num(cs, 'border-right-width'),
        bb = num(cs, 'border-bottom-width'), bl = num(cs, 'border-left-width');
    var pt = num(cs, 'padding-top'), pr = num(cs, 'padding-right'),
        pb = num(cs, 'padding-bottom'), pl = num(cs, 'padding-left');
    place(mBox, r.left - ml, r.top - mt, r.width + ml + mr, r.height + mt + mb);
    place(pBox, r.left, r.top, r.width, r.height);
    place(cBox, r.left + bl + pl, r.top + bt + pt,
          r.width - bl - br - pl - pr, r.height - bt - bb - pt - pb);
    var name = el.tagName.toLowerCase() +
      (el.id ? '#' + el.id : '') +
      (el.classList.length ? '.' + Array.prototype.join.call(el.classList, '.') : '');
    if (name.length > 64) { name = name.slice(0, 61) + '…'; }
    label.textContent = name + '  ' + Math.round(r.width) + '×' + Math.round(r.height);
    var ly = r.top - 26;
    if (ly < 2) { ly = r.bottom + 4; }
    label.style.left = Math.max(2, r.left) + 'px';
    label.style.top = ly + 'px';
    label.style.display = 'block';
  }

  function markSelected(el) {
    ensureOverlay();
    if (!el || !el.isConnected) { selBox.style.display = 'none'; return; }
    var r = el.getBoundingClientRect();
    place(selBox, r.left - 1, r.top - 1, r.width + 2, r.height + 2);
  }

  function cssEscapeIdent(s) {
    try { return CSS.escape(s); }
    catch (e) { return String(s).replace(/([^a-zA-Z0-9_-])/g, '\\$1'); }
  }

  function count(sel) {
    try { return document.querySelectorAll(sel).length; }
    catch (e) { return 0; }
  }

  // id > shortest class path > nth-child path
  function selectorFor(el) {
    if (!el || el.nodeType !== 1) { return null; }
    var tag = el.tagName.toLowerCase();
    if (tag === 'html' || tag === 'body') { return tag; }
    if (el.id && count('#' + cssEscapeIdent(el.id)) === 1) {
      return '#' + cssEscapeIdent(el.id);
    }
    var i, s;
    for (i = 0; i < el.classList.length; i++) {
      s = tag + '.' + cssEscapeIdent(el.classList[i]);
      if (count(s) === 1) { return s; }
    }
    var parent = el.parentElement;
    if (!parent) { return tag; }
    var ps = selectorFor(parent);
    s = ps + ' > ' + tag;
    if (count(s) === 1) { return s; }
    for (i = 0; i < el.classList.length; i++) {
      var s2 = ps + ' > ' + tag + '.' + cssEscapeIdent(el.classList[i]);
      if (count(s2) === 1) { return s2; }
    }
    var idx = Array.prototype.indexOf.call(parent.children, el) + 1;
    return ps + ' > ' + tag + ':nth-child(' + idx + ')';
  }

  function crumbFor(el) {
    return {
      tag: el.tagName.toLowerCase(),
      id: el.id || '',
      classes: Array.prototype.slice.call(el.classList),
      selector: selectorFor(el)
    };
  }

  function payloadFor(el) {
    var cs = getComputedStyle(el);
    var styles = {};
    for (var i = 0; i < PROPS.length; i++) {
      styles[PROPS[i]] = cs.getPropertyValue(PROPS[i]);
    }
    var inline = {};
    for (var j = 0; j < el.style.length; j++) {
      var p = el.style[j];
      inline[p] = el.style.getPropertyValue(p);
    }
    var ancestors = [];
    var a = el;
    while (a && a.nodeType === 1) {
      ancestors.unshift(crumbFor(a));
      if (a.tagName.toLowerCase() === 'html') { break; }
      a = a.parentElement;
    }
    var r = el.getBoundingClientRect();
    return {
      tag: el.tagName.toLowerCase(),
      id: el.id || '',
      classes: Array.prototype.slice.call(el.classList),
      selector: selectorFor(el),
      rect: { x: r.left, y: r.top, width: r.width, height: r.height },
      styles: styles,
      inline: inline,
      ancestors: ancestors
    };
  }

  function post(obj) {
    try { window.webkit.messageHandlers.plumb.postMessage(JSON.stringify(obj)); }
    catch (e) {}
  }

  function select(el) {
    if (!el || el.nodeType !== 1) { return; }
    if (overlay && overlay.contains(el)) { return; }
    selectedEl = el;
    markSelected(el);
    post({ type: 'selected', payload: payloadFor(el) });
  }

  function setPicking(on) {
    picking = !!on;
    if (picking) {
      ensureOverlay();
      document.documentElement.style.setProperty('cursor', 'crosshair', 'important');
    } else {
      document.documentElement.style.removeProperty('cursor');
      hideHover();
      hoverEl = null;
    }
    post({ type: 'pickState', picking: picking });
  }

  document.addEventListener('mousemove', function (e) {
    if (!picking) { return; }
    var t = e.target;
    if (!t || (overlay && overlay.contains(t))) { return; }
    if (t === hoverEl) { return; }
    hoverEl = t;
    showHover(t);
  }, true);

  ['click', 'mousedown', 'mouseup', 'pointerdown', 'pointerup', 'auxclick', 'dblclick']
    .forEach(function (type) {
      document.addEventListener(type, function (e) {
        if (!picking) { return; }
        e.preventDefault();
        e.stopPropagation();
        e.stopImmediatePropagation();
        if (type === 'click') {
          var t = e.target;
          if (t && !(overlay && overlay.contains(t))) { select(t); }
          setPicking(false);
        }
      }, true);
    });

  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && picking) {
      e.preventDefault();
      e.stopPropagation();
      setPicking(false);
    }
  }, true);

  window.addEventListener('scroll', function () {
    if (selectedEl) { markSelected(selectedEl); }
    if (picking && hoverEl) { showHover(hoverEl); }
  }, true);

  window.addEventListener('resize', function () {
    if (selectedEl) { markSelected(selectedEl); }
  });

  window.__plumb = {
    setPicking: setPicking,

    // Full replacement of the Plumb-managed sheet. Values arrive !important
    // so they beat the page's own rules without touching element.style.
    applyCSS: function (text) {
      var s = document.getElementById('__plumb_sheet');
      if (!s) {
        s = document.createElement('style');
        s.id = '__plumb_sheet';
        document.documentElement.appendChild(s);
      }
      s.textContent = text;
      if (selectedEl) {
        requestAnimationFrame(function () { markSelected(selectedEl); });
      }
    },

    selectBySelector: function (sel) {
      try {
        var el = document.querySelector(sel);
        if (el) { select(el); }
      } catch (e) {}
    },

    refreshSelected: function () {
      if (selectedEl && selectedEl.isConnected) {
        post({ type: 'selected', payload: payloadFor(selectedEl) });
      }
    }
  };

  post({ type: 'ready' });
})();
"""#

/// Built-in start page — something to pick at before you have a URL.
let welcomeHTML = #"""
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<title>Plumb</title>
<style>
  :root { color-scheme: light dark; }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    font-family: -apple-system, "Helvetica Neue", sans-serif;
    background: #101623;
    color: #e8ecf4;
    min-height: 100vh;
  }
  .wrap { max-width: 760px; margin: 0 auto; padding: 56px 32px; }
  #hero {
    background: linear-gradient(135deg, #16233a, #0e2b33);
    border: 1px solid #24344f;
    border-radius: 16px;
    padding: 40px 36px;
    margin-bottom: 28px;
  }
  #hero h1 { margin: 0 0 10px; font-size: 34px; font-weight: 700; letter-spacing: -0.5px; }
  #hero p { margin: 0; color: #9fb0c9; font-size: 16px; line-height: 1.6; }
  kbd {
    background: #24344f; border-radius: 5px; padding: 2px 7px;
    font-family: Menlo, monospace; font-size: 13px; color: #cfe0f5;
  }
  .cards { display: flex; gap: 16px; }
  .card {
    flex: 1; background: #16202f; border: 1px solid #24344f;
    border-radius: 12px; padding: 22px 20px;
  }
  .card h2 { margin: 0 0 8px; font-size: 15px; font-weight: 600; color: #cfe0f5; }
  .card p { margin: 0; font-size: 13px; line-height: 1.55; color: #8b9cb5; }
  #cta {
    display: inline-block; margin-top: 22px; padding: 10px 22px;
    background: #2f6fed; color: white; border: none; border-radius: 8px;
    font-size: 14px; font-weight: 600; cursor: pointer;
  }
  #cta:hover { background: #4381f5; }
</style>
</head>
<body>
  <div class="wrap">
    <section id="hero">
      <h1>Drop the line.</h1>
      <p>Type a URL above, or press <kbd>&#8984;O</kbd> to open a local HTML file.
         Then press <kbd>&#8984;P</kbd> and click any element &mdash; this page included &mdash;
         to start editing its styles live.</p>
      <button id="cta">Try picking this button</button>
    </section>
    <div class="cards">
      <div class="card">
        <h2>1 &middot; Pick</h2>
        <p>Arm pick mode and hover: margins, padding, and content light up like devtools. Click to lock on.</p>
      </div>
      <div class="card">
        <h2>2 &middot; Tune</h2>
        <p>Color wells, steppers, and segmented controls in the inspector write straight into the page.</p>
      </div>
      <div class="card">
        <h2>3 &middot; Copy</h2>
        <p>Every change accumulates as clean CSS rules in the drawer. &#8984;&#8679;C and paste into your codebase.</p>
      </div>
    </div>
  </div>
</body>
</html>
"""#
