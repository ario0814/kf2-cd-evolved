/*
 * CD Evolved: shows the stock KF2 WebAdmin pages in the visitor's language.
 *
 * A dedicated server always runs in English, and KF2 ships the WebAdmin text
 * in English only.  xVoteWebApp serves this script at <webadmin>/cde/i18n.js
 * with the dictionary of one language appended (cdeI18n.load), and every page
 * starts it from its header (cdeI18n.start).  The script replaces the English
 * text of the page, and of anything the page adds later (chat, game summary),
 * and puts the language menu in the page header.  The CD pages are translated
 * on the server and are left alone here.
 *
 * Tools/Make-WebText.ps1 copies this file into CD_WebDict.uc; edit it here and
 * build again.
 */
(function () {
	'use strict';

	var exact = {}, blocks = {}, tips = {}, patterns = [];
	var TIP = /^\?INT\?webadmin\.[A-Za-z0-9_]+ Tooltips\.([A-Za-z0-9_]+)\?$/;
	var SKIP = '.cde, #cdeLang, script, style, textarea, pre, code';

	function norm(s) {
		return s.replace(/\s+/g, ' ').trim();
	}

	function escapeRe(s) {
		return s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
	}

	// The translation of one text, or null to leave it.
	function lookup(text) {
		var n = norm(text), m, i, k;
		if (!n) {
			return null;
		}
		if (Object.prototype.hasOwnProperty.call(exact, n)) {
			return exact[n];
		}
		m = TIP.exec(n);
		if (m) {
			// KF2 has no text for this tooltip: ours, or nothing rather than the placeholder
			return Object.prototype.hasOwnProperty.call(tips, m[1]) ? tips[m[1]] : '';
		}
		for (i = 0; i < patterns.length; i++) {
			m = patterns[i].re.exec(n);
			if (m) {
				k = 1;
				return patterns[i].to.replace(/%s/g, function () {
					return m[k++] || '';
				});
			}
		}
		return null;
	}

	function skipped(el) {
		return !el || (el.closest && el.closest(SKIP));
	}

	function fixText(node) {
		var v = node.nodeValue, t = lookup(v);
		if (t !== null) {
			node.nodeValue = v.match(/^\s*/)[0] + t + v.match(/\s*$/)[0];
		}
	}

	function fixAttrs(el) {
		var names = ['title', 'placeholder', 'alt'], i, v, t;
		for (i = 0; i < names.length; i++) {
			v = el.getAttribute(names[i]);
			if (v) {
				t = lookup(v);
				if (t !== null) {
					el.setAttribute(names[i], t);
				}
			}
		}
		if (el.tagName === 'INPUT' && /^(submit|button|reset)$/i.test(el.type) && el.value) {
			t = lookup(el.value);
			if (t !== null) {
				el.value = t;
			}
		}
	}

	// A paragraph that markup splits into pieces (<code>, <strong>) is translated whole.
	function fixBlock(el) {
		var n;
		if (!el.firstElementChild || el.querySelector('input, select, textarea, table, div')) {
			return false;
		}
		n = norm(el.textContent);
		if (!Object.prototype.hasOwnProperty.call(blocks, n)) {
			return false;
		}
		el.textContent = blocks[n];
		return true;
	}

	function fixElement(el) {
		var c;
		if (fixBlock(el)) {
			return;
		}
		fixAttrs(el);
		for (c = el.firstChild; c; c = c.nextSibling) {
			if (c.nodeType === 3) {
				fixText(c);
			}
		}
	}

	function walk(root) {
		var all, i;
		if (root.nodeType === 3) {
			if (!skipped(root.parentElement)) {
				fixText(root);
			}
			return;
		}
		if (root.nodeType !== 1 || skipped(root)) {
			return;
		}
		fixElement(root);
		all = root.getElementsByTagName('*');
		for (i = 0; i < all.length; i++) {
			if (!skipped(all[i])) {
				fixElement(all[i]);
			}
		}
	}

	function fixTitle() {
		var p = document.title.split(' - '), t;
		if (p.length > 1) {
			t = lookup(p.slice(1).join(' - '));
			if (t !== null) {
				document.title = p[0] + ' - ' + t;
			}
		}
	}

	// The language menu, on top of the navigation of every page, and the one way back to the new screens (WebAdmin v2).
	function menu(lang, choice, label, autoName, langs, back) {
		var nav = document.getElementById('menu'), box, sel, i, o, b;
		if (!nav || document.getElementById('cdeLang')) {
			return;
		}
		box = document.createElement('div');
		box.id = 'cdeLang';
		box.style.cssText = 'margin:0 0 10px;padding:6px 10px;background:rgba(0,0,0,.45);border:1px solid #3a1414;font-size:12px;color:#bbb;text-transform:none;letter-spacing:0';
		box.innerHTML = label + ' ';
		sel = document.createElement('select');
		sel.style.cssText = 'background:#1c1c1c;color:#eee;border:1px solid #555;padding:2px 4px;font-size:12px;text-transform:none;max-width:150px';
		o = document.createElement('option');
		o.value = 'auto';
		o.innerHTML = autoName;
		sel.appendChild(o);
		for (i = 0; i < langs.length; i++) {
			o = document.createElement('option');
			o.value = langs[i][0];
			o.innerHTML = langs[i][1];
			sel.appendChild(o);
		}
		sel.value = choice || 'auto';
		sel.onchange = function () {
			var x = new XMLHttpRequest();
			x.open('GET', window.webadminPath + '/cde/lang?l=' + encodeURIComponent(sel.value), true);
			x.onload = x.onerror = function () {
				location.reload();
			};
			x.send();
		};
		box.appendChild(sel);
		if (back) {
			b = document.createElement('button');
			b.type = 'button';
			b.innerHTML = back;
			b.style.cssText = 'display:block;width:100%;margin-top:6px;padding:4px 8px;background:#1c1c1c;color:#eee;border:1px solid #555;font-size:12px;cursor:pointer;text-transform:none';
			b.onclick = function () {
				// CD_AdminV2.UsesOldScreens reads this cookie; app.js sets it
				document.cookie = 'cdeui=; path=' + (window.webadminPath || '/') + '; max-age=0; SameSite=Lax';
				location.href = window.webadminPath + '/cde/v2/';
			};
			box.appendChild(b);
		}
		nav.insertBefore(box, nav.firstChild);
	}

	// The CD entries of the navigation: [href, label, description] (HTML).
	function relabel(items) {
		var i, a, s, tmp = document.createElement('span');
		for (i = 0; i < items.length; i++) {
			a = document.querySelector('#menu a[href="' + items[i][0] + '"]');
			if (!a) {
				continue;
			}
			tmp.innerHTML = items[i][2];
			a.title = tmp.textContent;
			s = a.getElementsByTagName('span')[0];
			(s || a).innerHTML = items[i][1];
		}
	}

	window.cdeI18n = {
		// One text, for the WebAdmin v2 page: the translation, or null.
		text: function (s) {
			var n = norm(s);
			return Object.prototype.hasOwnProperty.call(blocks, n) ? blocks[n] : lookup(s);
		},
		// keys: "<kind><English>" joined by "~" (kind T text, P pattern, B paragraph,
		// G missing tooltip); values: the same order, empty when not translated.
		// Both are %u-escaped (unescape) so that they stay plain ASCII on the server.
		load: function (keys, values) {
			var k = keys.split('~'), v = values.split('~'), i, kind, en, to;
			for (i = 0; i < k.length; i++) {
				to = v[i] ? unescape(v[i]) : '';
				if (!to) {
					continue;
				}
				kind = k[i].charAt(0);
				en = unescape(k[i].substring(1));
				if (kind === 'T') {
					exact[en] = to;
				} else if (kind === 'B') {
					blocks[en] = to;
				} else if (kind === 'G') {
					tips[en] = to;
				} else if (kind === 'P') {
					patterns.push({
						re: new RegExp('^' + escapeRe(en).replace(/%s/g, '(.+?)') + '$'),
						len: en.length,
						to: to
					});
				}
			}
			// the longest first: "Map list #%s (active)" before "Map list #%s"
			patterns.sort(function (a, b) {
				return b.len - a.len;
			});
		},
		start: function (lang, choice, label, autoName, langs, nav, back) {
			function go() {
				menu(lang, choice, label, autoName, langs, back);
				relabel(nav || []);
				walk(document.body);
				fixTitle();
				if (window.MutationObserver) {
					new MutationObserver(function (list) {
						var i, j;
						for (i = 0; i < list.length; i++) {
							for (j = 0; j < list[i].addedNodes.length; j++) {
								walk(list[i].addedNodes[j]);
							}
						}
					}).observe(document.body, { childList: true, subtree: true });
				}
			}
			if (document.readyState === 'loading') {
				document.addEventListener('DOMContentLoaded', go);
			} else {
				go();
			}
		}
	};
}());
