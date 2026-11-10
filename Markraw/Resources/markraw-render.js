// SPDX-License-Identifier: GPL-3.0-or-later
//
// Mermaid diagrams + LaTeX math for Markraw's rendered markdown, shared by the
// app page (inlined by HTMLRenderer) and the QuickLook extension (loaded with
// <script src>). Follows GitHub's syntax:
//
//   inline math   $…$  and  $`…`$      (also $$…$$ mid-line, display style)
//   block math    $$ … $$ on their own lines, and ```math fences
//   diagrams      ```mermaid fences
//   alerts        > [!NOTE] / [!TIP] / [!IMPORTANT] / [!WARNING] / [!CAUTION]
//
// `$…$` rules: the opening `$` can't be followed by whitespace; the closing
// `$` can't be preceded by whitespace or followed by a digit; `\$` is a
// literal dollar. So "costs $5 and $10" stays text.
//
// Parsing (marked) only emits placeholders — `.math` elements holding the
// escaped TeX and `pre.mermaid` holding the escaped diagram source. After the
// HTML is in the DOM, `render(root)` loads KaTeX / Mermaid on demand (only
// when the document actually contains math / a diagram) and renders them.
// The libraries are never inlined into ordinary pages: they're fetched from
// `config.assetBase` (the app's markraw-preview://assets host, or the
// QuickLook bundle's vendor/ folder), unless the page already defines them
// (an exported standalone HTML file inlines what it needs).
//
// The minimum OS is macOS 13.3 (Safari 16.4 WebKit): Mermaid's bundle uses
// ES2022 class static blocks, which older WebKit can't parse. Don't use
// syntax newer than that WebKit here — a syntax error in this file would
// take down the whole page.
(function (global) {
    'use strict';

    var config = {
        assetBase: 'markraw-preview://assets/',
        mermaidTheme: 'default'
    };

    // Subtrees whose text isn't searchable prose: KaTeX's hidden MathML copy
    // (it would double every match inside a formula), diagram SVGs, and not-
    // yet-rendered placeholders (their text is about to be replaced).
    // Math whose rendering failed keeps its TeX visible, so it stays
    // searchable (like the editor, which searches the source).
    var SEARCH_SKIP = '.katex-mathml, svg, pre.mermaid, .mermaid-diagram, .math:not(.math-rendered):not(.math-failed)';
    // How long search/scroll wait on a render before going ahead anyway.
    var RENDER_WAIT_TIMEOUT_MS = 5000;

    function escapeHTML(s) {
        return String(s)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;');
    }

    function isSpace(ch) { return /\s/.test(ch); }

    // ---------------------------------------------------------------- loader

    var LIBS = {
        katex: {
            scripts: ['katex/katex.min.js'],
            styles: ['katex/katex.min.css'],
            ready: function () { return typeof global.katex !== 'undefined'; }
        },
        mermaid: {
            scripts: ['mermaid.min.js'],
            styles: [],
            ready: function () { return typeof global.mermaid !== 'undefined'; }
        }
    };
    var loading = {};

    function loadElement(tag, attrs) {
        return new Promise(function (resolve, reject) {
            var el = document.createElement(tag);
            Object.keys(attrs).forEach(function (k) { el[k] = attrs[k]; });
            el.onload = function () { resolve(); };
            el.onerror = function () {
                reject(new Error('Could not load ' + (attrs.src || attrs.href)));
            };
            document.head.appendChild(el);
        });
    }

    /// Resolves once library `name` is usable; loads it (once) if needed.
    function ensureLib(name) {
        var lib = LIBS[name];
        if (!lib) return Promise.reject(new Error('Unknown library ' + name));
        if (lib.ready()) return Promise.resolve();
        if (!loading[name]) {
            var base = config.assetBase;
            var styles = lib.styles.map(function (s) {
                return loadElement('link', { rel: 'stylesheet', href: base + s });
            });
            var scripts = lib.scripts.map(function (s) {
                return loadElement('script', { src: base + s });
            });
            loading[name] = Promise.all(styles.concat(scripts)).catch(function (err) {
                delete loading[name]; // allow a retry on the next render
                throw err;
            });
        }
        return loading[name];
    }

    // ----------------------------------------------------------- marked math

    var inlineMath = {
        name: 'markrawMath',
        level: 'inline',
        start: function (src) {
            var i = src.indexOf('$');
            return i < 0 ? undefined : i;
        },
        tokenizer: function (src) {
            if (src.charAt(0) !== '$') return undefined;
            var m;
            // $`…`$ — backtick-delimited, so the TeX may contain `$`.
            if ((m = /^\$(`+)([\s\S]+?)\1\$/.exec(src))) {
                return { type: 'markrawMath', raw: m[0], text: m[2].trim(), displayMode: false };
            }
            // $$…$$ mid-line: display style inside the paragraph.
            if ((m = /^\$\$((?:\\[\s\S]|[^\\$])+?)\$\$/.exec(src))) {
                if (!m[1].trim()) return undefined;
                return { type: 'markrawMath', raw: m[0], text: m[1].trim(), displayMode: true };
            }
            if (src.charAt(1) === '$') return undefined;
            // $…$ — content runs to the next unescaped `$`.
            if ((m = /^\$((?:\\[\s\S]|[^\\$])+)\$/.exec(src))) {
                var tex = m[1];
                var after = src.charAt(m[0].length);
                if (isSpace(tex.charAt(0)) || isSpace(tex.charAt(tex.length - 1))) return undefined;
                if (/[0-9]/.test(after)) return undefined;
                return { type: 'markrawMath', raw: m[0], text: tex, displayMode: false };
            }
            return undefined;
        },
        renderer: function (token) {
            return '<span class="math ' + (token.displayMode ? 'math-display' : 'math-inline') + '">'
                + escapeHTML(token.text) + '</span>';
        }
    };

    var blockMath = {
        name: 'markrawMathBlock',
        level: 'block',
        start: function (src) {
            var m = /^ {0,3}\$\$/m.exec(src);
            return m ? m.index : undefined;
        },
        tokenizer: function (src) {
            // $$ starting a line, closed by $$ ending a line; the TeX may
            // span lines but not a blank one (so a stray $$ can't swallow
            // the rest of the document). TOCItem.mathBlockEnd mirrors this.
            var m = /^ {0,3}\$\$((?:\\[\s\S]|[^\\$\n]|\n(?![ \t]*\n))+?)\$\$[ \t]*(?:\n+|$)/.exec(src);
            if (!m || !m[1].trim()) return undefined;
            return { type: 'markrawMathBlock', raw: m[0], text: m[1].trim() };
        },
        renderer: function (token) {
            return '<div class="math math-display">' + escapeHTML(token.text) + '</div>\n';
        }
    };

    // --------------------------------------------------------- GitHub alerts
    //
    // `> [!NOTE]` … blockquotes become GitHub's alert markup (styled by the
    // bundled github-markdown.css). GitHub's rules: the marker is alone on the
    // blockquote's first line (trailing whitespace allowed), the type is
    // case-insensitive, the alert needs a body, an unknown type or text after
    // the marker leaves a plain blockquote, and only top-level blockquotes
    // convert (not ones nested in a blockquote or a list). Titles stay English,
    // as on GitHub.
    //
    // Icons: GitHub Primer Octicons (16px info, light-bulb, report, alert,
    // stop), MIT License, Copyright (c) GitHub Inc.

    var ALERTS = {
        note: { title: 'Note', icon: 'info', path: 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z' },
        tip: { title: 'Tip', icon: 'light-bulb', path: 'M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.223.264.47.556.673.848.284.411.537.896.621 1.49a.75.75 0 0 1-1.484.211c-.04-.282-.163-.547-.37-.847a8.456 8.456 0 0 0-.542-.68c-.084-.1-.173-.205-.268-.32C3.201 7.75 2.5 6.766 2.5 5.25 2.5 2.31 4.863 0 8 0s5.5 2.31 5.5 5.25c0 1.516-.701 2.5-1.328 3.259-.095.115-.184.22-.268.319-.207.245-.383.453-.541.681-.208.3-.33.565-.37.847a.751.751 0 0 1-1.485-.212c.084-.593.337-1.078.621-1.489.203-.292.45-.584.673-.848.075-.088.147-.173.213-.253.561-.679.985-1.32.985-2.304 0-2.06-1.637-3.75-4-3.75ZM5.75 12h4.5a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1 0-1.5ZM6 15.25a.75.75 0 0 1 .75-.75h2.5a.75.75 0 0 1 0 1.5h-2.5a.75.75 0 0 1-.75-.75Z' },
        important: { title: 'Important', icon: 'report', path: 'M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25Zm1.75-.25a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z' },
        warning: { title: 'Warning', icon: 'alert', path: 'M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z' },
        caution: { title: 'Caution', icon: 'stop', path: 'M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z' }
    };
    // The marker line: `[!TYPE]`, then only whitespace up to the line end.
    var ALERT_MARKER = /^ {0,3}\[!([A-Za-z]+)\][ \t]*(?:\n|$)/;
    // The marker as marked rendered it at the start of the first paragraph
    // (a trailing double space becomes <br>).
    var ALERT_MARKER_HTML = /^<p> {0,3}\[![A-Za-z]+\][ \t]*(?:<br>)?\s*/;

    /// The alert type of a top-level blockquote token, or undefined.
    function alertType(token) {
        var first = token.tokens && token.tokens[0];
        if (!first || first.type !== 'paragraph') return undefined;
        var m = ALERT_MARKER.exec(first.text);
        if (!m) return undefined;
        var type = m[1].toLowerCase();
        if (!ALERTS.hasOwnProperty(type)) return undefined;
        // An alert needs a body: more text in the paragraph, or more blocks.
        var hasBody = first.text.slice(m[0].length).trim() !== ''
            || token.tokens.slice(1).some(function (t) { return t.type !== 'space'; });
        return hasBody ? type : undefined;
    }

    function renderAlert(type, bodyHTML) {
        var a = ALERTS[type];
        return '<div class="markdown-alert markdown-alert-' + type + '">'
            + '<p class="markdown-alert-title"><svg class="octicon octicon-' + a.icon + ' mr-2"'
            + ' viewBox="0 0 16 16" version="1.1" width="16" height="16" aria-hidden="true">'
            + '<path d="' + a.path + '"></path></svg>' + a.title + '</p>\n'
            + bodyHTML + '</div>\n';
    }

    /// Register the math syntax, the mermaid/math fences and GitHub alerts
    /// with `marked`. Call after marked.setOptions (which replaces the renderer).
    function install(marked) {
        marked.use({
            extensions: [blockMath, inlineMath],
            hooks: {
                // Only the top-level token list reaches this hook, which is
                // what keeps nested blockquotes from converting.
                processAllTokens: function (tokens) {
                    tokens.forEach(function (t) {
                        if (t.type === 'blockquote') t.markrawAlert = alertType(t);
                    });
                    return tokens;
                }
            },
            renderer: {
                blockquote: function (token) {
                    if (!token.markrawAlert) return false;
                    var body = this.parser.parse(token.tokens);
                    // Drop the marker (and its paragraph, if it was alone).
                    // If marked rendered it as something else (say, a link
                    // to a `[!note]: …` definition), stay a blockquote.
                    if (!ALERT_MARKER_HTML.test(body)) return false;
                    body = body.replace(ALERT_MARKER_HTML, '<p>').replace(/^<p><\/p>\n?/, '');
                    return renderAlert(token.markrawAlert, body);
                },
                code: function (token) {
                    var lang = ((token.lang || '').match(/^\S*/) || [''])[0].toLowerCase();
                    if (lang === 'mermaid') {
                        // No <code>, so highlight.js leaves it alone.
                        return '<pre class="mermaid">' + escapeHTML(token.text) + '</pre>\n';
                    }
                    if (lang === 'math') {
                        return '<div class="math math-display">' + escapeHTML(token.text) + '</div>\n';
                    }
                    return false; // everything else: marked's default
                }
            }
        });
        injectStyles();
    }

    function injectStyles() {
        if (document.getElementById('markraw-render-style')) return;
        var style = document.createElement('style');
        style.id = 'markraw-render-style';
        style.textContent = [
            '.markdown-body .math-display { display: block; overflow-x: auto; overflow-y: hidden; }',
            '.markdown-body div.math-display { margin: 0 0 16px; }',
            '.markdown-body .math-display .katex-display { margin: 0.5em 0; }',
            '.markdown-body .mermaid-diagram { margin: 0 0 16px; text-align: center; overflow-x: auto; }',
            '.markdown-body .mermaid-diagram svg { max-width: 100%; height: auto; }',
            '.markdown-body .mermaid-diagram.mermaid-stale { opacity: 0.6; }',
            '.markdown-body .mermaid-error { margin: 0 0 16px; padding: 8px 12px; border-radius: 6px;',
            '  border: 1px solid rgba(207, 34, 46, 0.45); background: rgba(207, 34, 46, 0.08); }',
            '.markdown-body .mermaid-error-title { font-weight: 600; color: #cf222e; }',
            '@media print { .markdown-body .mermaid-diagram, .markdown-body .math-display { break-inside: avoid; } }'
        ].join('\n');
        document.head.appendChild(style);
    }

    // ------------------------------------------------------------ rendering

    function renderMath(nodes) {
        nodes.forEach(function (el) {
            var display = el.classList.contains('math-display');
            try {
                global.katex.render(el.textContent, el, {
                    displayMode: display, throwOnError: false, trust: false
                });
            } catch (e) {
                // throwOnError:false reports TeX errors inline; anything that
                // still throws leaves the source visible (and searchable).
                el.classList.add('math-failed');
                return;
            }
            el.classList.add('math-rendered');
        });
    }

    // Rendered diagrams by source, so re-rendering a document (split-mode
    // typing) only renders diagrams that changed. Bounded, oldest first out.
    var diagramCache = new Map();
    var CACHE_LIMIT = 64;
    var mermaidInitialized = false;
    var mermaidQueue = Promise.resolve();
    var diagramSeq = 0;
    // The diagram nodes of the previous render, by position: shown (dimmed)
    // in place of a changed diagram until its new version is ready, so a
    // diagram being edited doesn't flash back to source on every keystroke.
    var previousDiagrams = [];

    function initMermaid() {
        if (mermaidInitialized) return;
        global.mermaid.initialize({
            startOnLoad: false,
            securityLevel: 'strict',
            theme: config.mermaidTheme,
            suppressErrorRendering: true
        });
        mermaidInitialized = true;
    }

    function cacheDiagram(source, entry) {
        diagramCache.delete(source);
        diagramCache.set(source, entry);
        if (diagramCache.size > CACHE_LIMIT) {
            diagramCache.delete(diagramCache.keys().next().value);
        }
    }

    function diagramNode(entry) {
        var div = document.createElement('div');
        if (entry.svg !== undefined) {
            div.className = 'mermaid-diagram';
            div.innerHTML = entry.svg;
        } else {
            div.className = 'mermaid-error';
            var title = document.createElement('div');
            title.className = 'mermaid-error-title';
            title.textContent = 'Mermaid syntax error';
            var msg = document.createElement('pre');
            msg.textContent = entry.error;
            div.appendChild(title);
            div.appendChild(msg);
        }
        return div;
    }

    /// Render `source` (serialized: mermaid.render isn't reentrant).
    function renderDiagram(source) {
        var job = mermaidQueue.then(function () {
            if (diagramCache.has(source)) return diagramCache.get(source);
            var id = 'markraw-mermaid-' + (++diagramSeq);
            return Promise.resolve()
                .then(function () { return global.mermaid.render(id, source); })
                .then(function (result) {
                    var entry = { svg: result.svg };
                    cacheDiagram(source, entry);
                    return entry;
                }, function (err) {
                    // Mermaid can leave its scratch element behind on failure.
                    var scratch = document.getElementById('d' + id);
                    if (scratch) scratch.remove();
                    var entry = { error: String((err && (err.message || err.str)) || err).trim() };
                    cacheDiagram(source, entry);
                    return entry;
                });
        });
        mermaidQueue = job.catch(function () {});
        return job;
    }

    /// Synchronously swaps in cached diagrams (no flicker), then renders the
    /// rest. `isCurrent()` is false once a newer render has replaced the DOM.
    function renderMermaid(nodes, isCurrent) {
        initMermaid();
        var pending = [];
        var current = [];
        nodes.forEach(function (pre, i) {
            var source = pre.textContent;
            var cached = diagramCache.get(source);
            if (cached) {
                var node = diagramNode(cached);
                pre.replaceWith(node);
                current[i] = node;
                return;
            }
            var placeholder = pre;
            var prev = previousDiagrams[i];
            if (prev && prev.classList.contains('mermaid-diagram')) {
                placeholder = prev.cloneNode(true);
                placeholder.classList.add('mermaid-stale');
                pre.replaceWith(placeholder);
            }
            current[i] = placeholder;
            pending.push(renderDiagram(source).then(function (entry) {
                if (!isCurrent()) return;
                var node = diagramNode(entry);
                placeholder.replaceWith(node);
                current[i] = node;
            }));
        });
        previousDiagrams = current;
        return Promise.all(pending);
    }

    function withLib(name, fn) {
        if (LIBS[name].ready()) {
            try { return Promise.resolve(fn()); } catch (e) { return Promise.reject(e); }
        }
        return ensureLib(name).then(fn);
    }

    var generation = 0;
    var latest = Promise.resolve();

    /// Render the math and diagrams under `root` (call after every innerHTML
    /// update). Whatever can be done synchronously — math once KaTeX is
    /// loaded, cached diagrams — happens before this returns, so the next
    /// paint already shows it. Sets body[data-render-state] to "pending" /
    /// "done" for the PDF exporter.
    function render(root) {
        var gen = ++generation;
        var isCurrent = function () { return gen === generation; };
        document.body.dataset.renderState = 'pending';

        var jobs = [];
        var math = Array.prototype.slice.call(root.querySelectorAll('.math'));
        if (math.length) {
            jobs.push(withLib('katex', function () {
                if (isCurrent()) renderMath(math);
            }).catch(function (err) {
                // KaTeX didn't load: the TeX source stays, searchable.
                math.forEach(function (el) { el.classList.add('math-failed'); });
                throw err;
            }));
        }
        var diagrams = Array.prototype.slice.call(root.querySelectorAll('pre.mermaid'));
        if (diagrams.length) {
            jobs.push(withLib('mermaid', function () {
                if (isCurrent()) return renderMermaid(diagrams, isCurrent);
            }));
        } else {
            previousDiagrams = [];
        }

        var done = Promise.all(jobs.map(function (job) {
            return job.catch(function (err) {
                if (global.console) console.error('[markraw-render]', err);
            });
        })).then(function () {
            // KaTeX fonts are font-display:block — invisible until loaded —
            // so wait for them before declaring the page done (PDF capture).
            if (!math.length || !document.fonts) return;
            void root.offsetHeight; // style/layout so the font loads start
            return document.fonts.ready;
        }).then(function () {
            if (isCurrent()) document.body.dataset.renderState = 'done';
        });
        latest = done;
        return done;
    }

    /// Resolves once the most recent render (including any started while
    /// waiting) has finished — or after RENDER_WAIT_TIMEOUT_MS, so a hung
    /// render can't block search forever.
    function whenDone() {
        var timeout = new Promise(function (resolve) {
            setTimeout(resolve, RENDER_WAIT_TIMEOUT_MS);
        });
        return Promise.race([settled(), timeout]);
    }

    function settled() {
        var p = latest;
        return p.then(function () {
            return p === latest ? undefined : settled();
        });
    }

    /// `true` when `node` (an element) should be skipped by in-page search.
    function isSearchSkipped(el) {
        return el.nodeType === 1 && el.matches(SEARCH_SKIP);
    }

    /// Text nodes under `root` that search may match, skipping the subtrees
    /// above.
    function searchableTextNodes(root) {
        var walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
            acceptNode: function (node) {
                if (node.nodeType === 3) return NodeFilter.FILTER_ACCEPT;
                return isSearchSkipped(node) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_SKIP;
            }
        });
        var nodes = [];
        while (walker.nextNode()) nodes.push(walker.currentNode);
        return nodes;
    }

    /// textContent of `el` minus the skipped subtrees.
    function searchableText(el) {
        if (el.closest && el.closest(SEARCH_SKIP)) return '';
        return searchableTextNodes(el).map(function (n) { return n.nodeValue; }).join('');
    }

    global.MarkrawRender = {
        configure: function (opts) {
            Object.keys(opts || {}).forEach(function (k) { config[k] = opts[k]; });
        },
        install: install,
        render: render,
        whenDone: whenDone,
        ensureLib: ensureLib,
        searchableTextNodes: searchableTextNodes,
        searchableText: searchableText
    };
})(window);
