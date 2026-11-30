# 0031. The website counts page views with self-hosted Umami, without cookies or stored IP addresses

- Status: accepted
- Date: 2026-11-29

## Context

Until now the website had no analytics, and its privacy page said so.
After the first public release (1.14.0), the maintainer wanted to know
which pages people read and where they come from (search, Reddit, Hacker
News), without giving visitor data to an analytics company. The
maintainer runs Umami, an open source page-view counter, on their own
server at `stats.makeinstall.dev`, for all the makeinstall.dev sites
(tux's site uses the same setup).

## Decision

- Every page built for the published site loads
  `https://stats.makeinstall.dev/s.js` with the site's Umami website id
  and `data-do-not-track="true"`. The tag comes from
  `website/layouts/_partials/head/stats.html`, included by `baseof.html`,
  and only when the build's base URL equals `params.statsSite`
  (`https://markraw.makeinstall.dev/`), so local builds, `make
  website-serve` and `make website-check` count nothing.
- `data-do-not-track` is set because the server doesn't honour Do Not
  Track by itself; the attribute makes the script skip browsers that send
  it.
- The script keeps the name `s.js`: generic ad-block lists match
  `script.js` and `umami.js`. Blocking the host changes nothing else on the
  site.
- What the server stores, as the privacy page states it: per visit, the
  page, referrer, browser, operating system, device type and approximate
  location (country, region, city). The IP address is used in memory for
  the location and an anonymous session id, never stored. No cookies:
  visits are told apart by a salted hash whose salt changes monthly. The
  data is kept with no time limit (Umami deletes nothing by itself; a limit
  would be set on the server for every site at once, and the privacy pages
  of every site would change together). Bots are excluded, and the server
  makes no outside calls.
- The app is unchanged: it still sends nothing about its users.

## Alternatives

- **No analytics** (as before): no idea which docs are read or where
  visitors come from.
- **A hosted analytics service** (Google Analytics, Plausible, and so on):
  visitor data goes to a company, and Google Analytics needs cookies and a
  consent banner.
- **GitHub's traffic graphs**: only cover the repository, not the website.

## Consequences

- `website/content/privacy.md` says the website counts page views, what's
  stored, and how Do Not Track and blocking work; it must change with the
  server's settings (retention, what's stored).
- The website loads one script from another host, `stats.makeinstall.dev`.
- The Umami website id is in `website/hugo.toml`; it's public by nature
  (every page view request carries it).
