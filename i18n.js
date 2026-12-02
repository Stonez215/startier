/* Screen translator (shared by King Jordan Media apps).
   Picks the language from the saved choice, else the phone/browser language, else English.
   Swaps English text on screen for the matching entry in window.<DICT> = { "English": [es, fr] }.
   "{}" in a key matches any changing part (a number, a name) and is carried into the translation. */
(function () {
  var cfg = window.I18N_CONFIG || {};
  var KEY = cfg.storageKey || 'app-lang';
  var LANGS = ['en', 'es', 'fr'];
  function pick() {
    try { var s = localStorage.getItem(KEY); if (LANGS.indexOf(s) > 0 || s === 'en') return s; } catch (e) {}
    var list = (navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language || 'en']);
    for (var i = 0; i < list.length; i++) { var c = String(list[i]).slice(0, 2).toLowerCase(); if (LANGS.indexOf(c) >= 0) return c; }
    return 'en';
  }
  var lang = pick();
  var LOCALES = { en: 'en-US', es: 'es-US', fr: 'fr-FR' };
  window.APP_LANG = lang;
  window.APP_LOCALE = LOCALES[lang];
  window.appLangSaved = function () { try { return localStorage.getItem(KEY) || ''; } catch (e) { return ''; } };
  window.setAppLang = function (l) { try { if (l) localStorage.setItem(KEY, l); else localStorage.removeItem(KEY); } catch (e) {} location.reload(); };
  document.documentElement.lang = lang;
  var col = lang === 'es' ? 0 : lang === 'fr' ? 1 : -1;
  window.t = function (s) { return tr(s) || s; };
  if (col < 0) return;

  var dict = window[cfg.dict || 'APP_DICT'] || {};
  var exact = Object.create(null), pats = [];
  var esc = function (s) { return s.replace(/[.*+?^$()|[\]\\]/g, '\\$&'); };
  Object.keys(dict).forEach(function (k) {
    var v = dict[k] && dict[k][col]; if (!v) return;
    if (k.indexOf('{}') < 0) { exact[k] = v; return; }
    var parts = k.split('{}');
    pats.push({ re: new RegExp('^' + parts.map(function (p) { return esc(p).replace(/\{/g, '\\{').replace(/\}/g, '\\}'); }).join('([\\s\\S]*?)') + '$'), out: v.split('{}'), n: parts.length - 1 });
  });
  pats.sort(function (a, b) { return b.re.source.length - a.re.source.length; });
  function sub(x) { var t = x.trim(); var r = t && exact[t]; return r ? x.replace(t, r) : x; }
  function tr(s) {
    if (col < 0 || !s) return null;
    var lead = /^([^A-Za-z0-9"'(]+)([\s\S]+)$/.exec(s);
    if (lead && !exact[s]) { var inner = tr0(lead[2]); if (inner) return lead[1] + inner; }
    return tr0(s);
  }
  function tr0(s) {
    if (exact[s]) return exact[s];
    for (var i = 0; i < pats.length; i++) {
      var m = pats[i].re.exec(s);
      if (m) { var o = pats[i].out, r = o[0]; for (var j = 1; j < o.length; j++) r += (m[j] !== undefined ? sub(m[j]) : '') + o[j]; return r; }
    }
    return null;
  }
  var SKIP = { SCRIPT: 1, STYLE: 1, TEXTAREA: 1, CODE: 1, PRE: 1 };
  var done = new WeakMap();
  function text(n) {
    var v = n.nodeValue; if (!v || done.get(n) === v) return;
    var p = n.parentNode; if (!p || SKIP[p.nodeName] || (p.closest && p.closest('[data-notr]'))) return;
    var t = v.trim(); if (!t || !/[A-Za-z]/.test(t)) return;
    var r = tr(t);
    if (r) { var out = v.replace(t, r); done.set(n, out); n.nodeValue = out; } else done.set(n, v);
  }
  var ATTRS = ['placeholder', 'title', 'aria-label', 'data-tip'];
  function attrs(el) {
    if (el.closest && el.closest('[data-notr]')) return;
    for (var i = 0; i < ATTRS.length; i++) {
      var a = el.getAttribute && el.getAttribute(ATTRS[i]); if (!a) continue;
      var r = tr(a.trim()); if (r) el.setAttribute(ATTRS[i], r);
    }
    if (el.nodeName === 'INPUT' && (el.type === 'button' || el.type === 'submit') && el.value) { var r2 = tr(el.value.trim()); if (r2) el.value = r2; }
  }
  function walk(root) {
    if (!root) return;
    if (root.nodeType === 3) { text(root); return; }
    if (root.nodeType !== 1 || SKIP[root.nodeName]) return;
    attrs(root);
    var w = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, null), n;
    while ((n = w.nextNode())) { if (n.nodeType === 3) text(n); else attrs(n); }
  }
  // Pop-ups (confirm/alert/prompt) carry their own text.
  ['alert', 'confirm', 'prompt'].forEach(function (f) {
    var o = window[f]; if (!o) return;
    window[f] = function (m) { var a = [].slice.call(arguments); if (typeof m === 'string') a[0] = tr(m.trim()) || m; return o.apply(window, a); };
  });
  function start() {
    walk(document.body);
    new MutationObserver(function (ms) {
      for (var i = 0; i < ms.length; i++) {
        var m = ms[i];
        if (m.type === 'characterData') text(m.target);
        else if (m.type === 'attributes') attrs(m.target);
        else for (var j = 0; j < m.addedNodes.length; j++) walk(m.addedNodes[j]);
      }
    }).observe(document.body, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ATTRS });
  }
  if (document.body) start(); else document.addEventListener('DOMContentLoaded', start);
})();
