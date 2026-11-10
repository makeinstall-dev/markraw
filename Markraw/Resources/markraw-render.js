// SPDX-License-Identifier: GPL-3.0-or-later
//
// Mermaid diagrams + LaTeX math for Markraw's rendered markdown, shared by the
// app page (inlined by HTMLRenderer) and the QuickLook extension (loaded with
// <script src>). Follows GitHub's syntax:
//
//   inline math   $…$  and  $`…`$      (also $$…$$ mid-line, display style)
//   block math    $$ … $$ on their own lines, and ```math fences
//   diagrams      ```mermaid fences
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

    /// Register the math syntax and the mermaid/math fences with `marked`.
    /// Call after marked.setOptions (which replaces the renderer).
    function install(marked) {
        marked.use({
            extensions: [blockMath, inlineMath],
            renderer: {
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
