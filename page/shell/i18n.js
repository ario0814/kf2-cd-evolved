/* CD Evolved web pages - the language shared by every tool (Tier list, analyzer,
   cycle editor and the frame). Each tool registers its own dictionary with add().
   The language is kept in localStorage 'cde.lang' (English when nothing is saved)
   and the frame tells its tools when it changes (postMessage {cde:true, lang}),
   so they redraw in place. All but English and Japanese are machine-assisted
   drafts, like the rest of the mod's text in those languages.

   Markup:  data-i18n="key"             text of the element
            data-i18n-html="key"        inner HTML (only for our own dictionary text)
            data-i18n-title="key"       title attribute
            data-i18n-placeholder="key" placeholder attribute
            data-i18n-aria="key"        aria-label attribute */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory(null);
  else root.CDI18n = factory(root);
})(typeof self !== 'undefined' ? self : this, function (win) {
  'use strict';
  const LANGS = [
    ['en', 'English'], ['ja', '日本語'], ['fr', 'Français'], ['it', 'Italiano'], ['de', 'Deutsch'], ['es', 'Español'], ['pl', 'Polski'],
    ['pt-BR', 'Português (BR)'], ['ru', 'Русский'], ['zh-CN', '简体中文'], ['zh-TW', '繁體中文'], ['ko', '한국어']
  ];
  const CODES = LANGS.map((l) => l[0]);
  const KEY = 'cde.lang';
  const DICT = {};
  CODES.forEach((c) => { DICT[c] = {}; });
  const listeners = [];

  // ?lang=xx in the address (the game's welcome screen links with it) comes
  // first and is kept as the choice; the KF2 folder names (INT, JPN…) also work
  const ALIAS = { int: 'en', jpn: 'ja', chn: 'zh-CN', cht: 'zh-TW', kor: 'ko', rus: 'ru', ptb: 'pt-BR', pt: 'pt-BR',
    fra: 'fr', ita: 'it', deu: 'de', esn: 'es', esl: 'es', pol: 'pl' };
  function fromAddress() {
    try {
      const m = /[?&]lang=([\w-]+)/i.exec((win && win.location && win.location.search) || '');
      if (!m) return '';
      const v = m[1].toLowerCase();
      const exact = CODES.find((c) => c.toLowerCase() === v);
      if (exact) return exact;
      if (ALIAS[v]) return ALIAS[v];
      if (v.startsWith('zh')) return /tw|hk|mo|hant/.test(v) ? 'zh-TW' : 'zh-CN';
      if (v.startsWith('pt')) return 'pt-BR';
      return CODES.find((c) => c === v.slice(0, 2)) || '';
    } catch (e) { return ''; }
  }

  function saved() {
    const a = fromAddress();
    if (a) {
      try { win.localStorage.setItem(KEY, a); } catch (e) { /* storage off */ }
      return a;
    }
    try {
      const s = win && win.localStorage.getItem(KEY);
      if (s && DICT[s]) return s;
    } catch (e) { /* storage off */ }
    return 'en';
  }
  let lang = saved();

  function add(dict) {
    Object.keys(dict).forEach((l) => {
      if (!DICT[l]) DICT[l] = {};
      Object.assign(DICT[l], dict[l]);
    });
    return api;
  }

  function t(key, vars) {
    let s = DICT[lang][key];
    if (s === undefined) s = DICT.en[key];
    if (s === undefined) return key;
    if (vars) Object.keys(vars).forEach((k) => { s = s.split('{' + k + '}').join(vars[k]); });
    return s;
  }
  const has = (key) => DICT.en[key] !== undefined;

  function apply(rootEl) {
    const el = rootEl || (win && win.document);
    if (!el || !el.querySelectorAll) return;
    el.querySelectorAll('[data-i18n]').forEach((e) => { e.textContent = t(e.dataset.i18n); });
    el.querySelectorAll('[data-i18n-html]').forEach((e) => { e.innerHTML = t(e.dataset.i18nHtml); });
    el.querySelectorAll('[data-i18n-title]').forEach((e) => { e.title = t(e.dataset.i18nTitle); });
    el.querySelectorAll('[data-i18n-placeholder]').forEach((e) => { e.placeholder = t(e.dataset.i18nPlaceholder); });
    el.querySelectorAll('[data-i18n-aria]').forEach((e) => { e.setAttribute('aria-label', t(e.dataset.i18nAria)); });
  }

  /** Change the language: save it, mark <html lang>, redraw the marked text, tell the listeners. */
  function setLang(l, opts) {
    const next = DICT[l] ? l : 'en';
    const o = opts || {};
    if (o.save !== false) { try { win && win.localStorage.setItem(KEY, next); } catch (e) { /* storage off */ } }
    if (next === lang && !o.force) return;
    lang = next;
    if (win && win.document) {
      win.document.documentElement.lang = lang;
      apply(win.document);
    }
    listeners.slice().forEach((cb) => { try { cb(lang); } catch (e) { if (win && win.console) win.console.error(e); } });
  }

  const onChange = (cb) => { listeners.push(cb); };

  if (win && win.addEventListener) {
    // the frame (index.html) says the language changed
    win.addEventListener('message', (ev) => {
      const d = ev.data;
      if (d && d.cde === true && typeof d.lang === 'string') setLang(d.lang, { save: false });
    });
    // another page of the same site changed it
    win.addEventListener('storage', (ev) => { if (ev.key === KEY && ev.newValue) setLang(ev.newValue, { save: false }); });
    if (win.document) win.document.documentElement.lang = lang;
  }

  const api = {
    LANGS, CODES, DICT, add, t, has, apply, setLang, onChange, fromAddress,
    get lang() { return lang; }
  };

  // the frame's own text (index.html)
  add({
    en: { 'shell.tools': 'Tools', 'shell.stats': 'Stats', 'shell.tierlist': 'Tier list', 'shell.analyzer': 'Analyzer', 'shell.editor': 'Cycle editor', 'shell.commands': 'Commands', 'shell.guide': 'Guide', 'shell.l10n': 'Translations', 'shell.language': 'Language' },
    ja: { 'shell.tools': 'ツール', 'shell.stats': '戦績', 'shell.tierlist': 'Tier list', 'shell.analyzer': 'アナライザー', 'shell.editor': 'サイクルエディター', 'shell.commands': 'コマンド', 'shell.guide': 'ガイド', 'shell.l10n': '翻訳', 'shell.language': '言語' },
    fr: {
      "shell.tools": "Outils",
      "shell.stats": "Stats",
      "shell.tierlist": "Liste des Tiers",
      "shell.analyzer": "Analyseur",
      "shell.editor": "Éditeur de cycles",
      "shell.commands": "Commandes",
      "shell.guide": "Guide",
      "shell.l10n": "Traductions",
      "shell.language": "Langue"
    },
    it: {
      "shell.tools": "Strumenti",
      "shell.stats": "Statistiche",
      "shell.tierlist": "Elenco dei Tier",
      "shell.analyzer": "Analizzatore",
      "shell.editor": "Editor dei cicli",
      "shell.commands": "Comandi",
      "shell.guide": "Guida",
      "shell.l10n": "Traduzioni",
      "shell.language": "Lingua"
    },
    de: {
      "shell.tools": "Tools",
      "shell.stats": "Statistik",
      "shell.tierlist": "Tier-Liste",
      "shell.analyzer": "Analyse",
      "shell.editor": "Cycle-Editor",
      "shell.commands": "Befehle",
      "shell.guide": "Anleitung",
      "shell.l10n": "Übersetzungen",
      "shell.language": "Sprache"
    },
    es: {
      "shell.tools": "Herramientas",
      "shell.stats": "Estadísticas",
      "shell.tierlist": "Lista de Tier",
      "shell.analyzer": "Analizador",
      "shell.editor": "Editor de ciclos",
      "shell.commands": "Comandos",
      "shell.guide": "Guía",
      "shell.l10n": "Traducciones",
      "shell.language": "Idioma"
    },
    pl: {
      "shell.tools": "Narzędzia",
      "shell.stats": "Statystyki",
      "shell.tierlist": "Lista Tier",
      "shell.analyzer": "Analizator",
      "shell.editor": "Edytor cykli",
      "shell.commands": "Komendy",
      "shell.guide": "Przewodnik",
      "shell.l10n": "Tłumaczenia",
      "shell.language": "Język"
    },
    'zh-CN': { 'shell.tools': '工具', 'shell.stats': '战绩', 'shell.tierlist': 'Tier 列表', 'shell.analyzer': '分析器', 'shell.editor': '刷怪循环编辑器', 'shell.commands': '命令', 'shell.guide': '指南', 'shell.l10n': '翻译', 'shell.language': '语言' },
    'zh-TW': { 'shell.tools': '工具', 'shell.stats': '戰績', 'shell.tierlist': 'Tier 列表', 'shell.analyzer': '分析器', 'shell.editor': '刷怪循環編輯器', 'shell.commands': '指令', 'shell.guide': '指南', 'shell.l10n': '翻譯', 'shell.language': '語言' },
    ko: { 'shell.tools': '도구', 'shell.stats': '전적', 'shell.tierlist': '티어 리스트', 'shell.analyzer': '분석기', 'shell.editor': '사이클 편집기', 'shell.commands': '명령어', 'shell.guide': '가이드', 'shell.l10n': '번역', 'shell.language': '언어' },
    ru: { 'shell.tools': 'Инструменты', 'shell.stats': 'Статистика', 'shell.tierlist': 'Тир-лист', 'shell.analyzer': 'Анализатор', 'shell.editor': 'Редактор циклов', 'shell.commands': 'Команды', 'shell.guide': 'Руководство', 'shell.l10n': 'Переводы', 'shell.language': 'Язык' },
    'pt-BR': { 'shell.tools': 'Ferramentas', 'shell.stats': 'Estatísticas', 'shell.tierlist': 'Lista de Tiers', 'shell.analyzer': 'Analisador', 'shell.editor': 'Editor de ciclos', 'shell.commands': 'Comandos', 'shell.guide': 'Guia', 'shell.l10n': 'Traduções', 'shell.language': 'Idioma' },
  });
  return api;
});
