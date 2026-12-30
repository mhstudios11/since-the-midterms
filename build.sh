#!/bin/sh
# Builds the public GitHub Pages copy (docs/index.html) from index.html.
# index.html is written for claude.ai artifacts, which add the document head
# (charset, viewport, base reset) when publishing. This script adds the same.
set -e
cd "$(dirname "$0")"
GC=$(sed -n 's/^GOATCOUNTER_CODE=//p' analytics.conf 2>/dev/null | tr -d '[:space:]')
case "$GC" in *[!a-z0-9-]*) echo "analytics.conf: bad GoatCounter code" >&2; exit 1 ;; esac
mkdir -p docs
{
  cat <<'HEAD'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<!-- Web app: installable on Android (manifest) and iPhone (Add to Home Screen), with a tab icon. -->
<link rel="manifest" href="manifest.webmanifest">
<link rel="icon" href="assets/icon.svg" type="image/svg+xml">
<link rel="icon" href="assets/favicon-32.png" sizes="32x32" type="image/png">
<link rel="icon" href="assets/favicon-16.png" sizes="16x16" type="image/png">
<link rel="apple-touch-icon" href="assets/apple-touch-icon.png">
<meta name="theme-color" content="#eef1f5" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#0e131c" media="(prefers-color-scheme: dark)">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="sincethemidterms">
<meta name="apple-mobile-web-app-status-bar-style" content="default">
<style>
:root { color-scheme: light; padding-top: env(safe-area-inset-top, 0px); padding-bottom: env(safe-area-inset-bottom, 0px); }
body { margin: 0; font-family: system-ui, -apple-system, "Segoe UI", sans-serif; font-size: 14px; }
img { max-width: 100%; }
[hidden] { display: none !important; }
</style>
HEAD
  cat index.html
  # Visitor counter: public build only, and only when analytics.conf has a code.
  if [ -n "$GC" ]; then
    cat <<COUNTER
<script>
(function () {
  if (location.hostname !== "sincethemidterms.org") return;
  var tabs = ["timeline", "bills", "reps", "peoples-voice", "election-results"], last = null;
  function count() {
    var h = location.hash.slice(1), k = tabs.indexOf(h) < 0 ? "timeline" : h;
    if (k === last || !window.goatcounter.count) return;
    last = k;
    window.goatcounter.count({ path: "/" + k, title: k });
  }
  window.goatcounter = { no_onload: true, no_events: true };
  var s = document.createElement("script");
  s.async = true;
  s.src = "https://gc.zgo.at/count.v4.js";
  s.crossOrigin = "anonymous";
  s.integrity = "sha384-nRw6qfbWyJha9LhsOtSb2YJDyZdKvvCFh0fJYlkquSFjUxp9FVNugbfy8q1jdxI+";
  s.dataset.goatcounter = "https://$GC.goatcounter.com/count";
  s.onload = count;
  document.head.appendChild(s);
  addEventListener("hashchange", count);
})();
</script>
COUNTER
  fi
  # Offline support for the installed app (sw.js). Public build only.
  cat <<'SW'
<script>
if ("serviceWorker" in navigator && /^(sincethemidterms\.org|localhost|127\.0\.0\.1)$/.test(location.hostname)) {
  addEventListener("load", function () { navigator.serviceWorker.register("sw.js"); });
}
</script>
SW
  printf '\n</body>\n</html>\n'
} > docs/index.html
mkdir -p docs/assets
cp assets/* docs/assets/
cp manifest.webmanifest sw.js docs/
# iPhones also look for these default addresses when a page's icon tag isn't available yet.
cp assets/apple-touch-icon.png docs/apple-touch-icon.png
cp assets/apple-touch-icon.png docs/apple-touch-icon-precomposed.png
touch docs/.nojekyll
# Link previews and crawlers read the HTML before any script runs. Stamp in today's day number
# (Eastern time) and add preview tags with the newest headline, so shared links show a real card.
python3 -I - docs/index.html index.html <<'PY'
import sys, re, json, html, datetime
from zoneinfo import ZoneInfo
out, src = sys.argv[1], sys.argv[2]
page, data = open(out).read(), open(src).read()
today = datetime.datetime.now(ZoneInfo("America/New_York")).date()
day = (today - datetime.date(2026, 11, 3)).days
ev = data[data.index("const EVENTS = ["):]
m = re.search(r'\bh: "((?:[^"\\]|\\.)*)"', ev)
latest = json.loads('"' + m.group(1) + '"') if m else ""
title = f"Since the Midterms: Day {day}"
desc = f"Day {day} since the 2026 midterms, with sources on every story." + (f" Latest: {latest}." if latest else "")
a = lambda v: html.escape(v, quote=True)
tags = "\n".join([
  '<link rel="canonical" href="https://sincethemidterms.org/">',
  '<meta property="og:type" content="website">',
  '<meta property="og:site_name" content="Since the Midterms">',
  f'<meta property="og:title" content="{a(title)}">',
  f'<meta property="og:description" content="{a(desc)}">',
  '<meta property="og:url" content="https://sincethemidterms.org/">',
  '<meta property="og:image" content="https://sincethemidterms.org/assets/icon-512.png">',
  '<meta property="og:image:width" content="512">',
  '<meta property="og:image:height" content="512">',
  '<meta property="og:image:alt" content="The STM app icon">',
  '<meta name="twitter:card" content="summary">',
  f'<meta name="twitter:title" content="{a(title)}">',
  f'<meta name="twitter:description" content="{a(desc)}">',
  '<meta name="twitter:image" content="https://sincethemidterms.org/assets/icon-512.png">',
])
page = page.replace('<link rel="manifest"', tags + '\n<link rel="manifest"', 1)
page = re.sub(r'(<span class="count" id="daycount">)Day \d+(</span>)', rf'\g<1>Day {day}\g<2>', page, count=1)
open(out, "w").write(page)
PY
# Search engines read the HTML before any script runs, and the timeline is drawn by a script.
# Write the stories into the page as plain HTML; the script replaces them with the full
# timeline when a visitor's page loads. If anything here fails, publish without the snapshot.
python3 -I - docs/index.html index.html <<'PY' || echo "Story snapshot skipped (build continues)" >&2
import sys, re, json, html, datetime
out, src = sys.argv[1], sys.argv[2]
page, data = open(out).read(), open(src).read()
STR = r'"((?:[^"\\]|\\.)*)"'
js = lambda s: json.loads('"' + s + '"')
esc = lambda s: html.escape(s, quote=True)
labels = {k: js(v) for k, v in re.findall(r'^\s*(\w+):\s*\{ label: ' + STR, data[data.index("const CATS = {"):], re.M)}
body = data[data.index("const EVENTS = ["):data.index("const PULSE_TYPES = {")]
starts = [m.start() for m in re.finditer(r'\{ d: "\d{4}-\d{2}-\d{2}"', body)] + [len(body)]
events = []
for a, b in zip(starts, starts[1:]):
    e = body[a:b]
    get = lambda k: (lambda m: js(m.group(1)) if m else "")(re.search(r'\b' + k + r': ' + STR, e))
    s = e[e.index("s: [") :] if "s: [" in e else ""
    srcs = [(js(n), js(u)) for n, u in re.findall(r'\[' + STR + r',\s*' + STR + r'\]', s)]
    ev = {"d": get("d"), "cat": get("cat"), "h": get("h"), "p": get("p"), "s": srcs, "dev": bool(re.search(r'\bdev: true', e))}
    if not (ev["d"] and ev["h"] and ev["p"]):
        raise SystemExit("story without a date, headline or summary near: " + e[:80])
    events.append(ev)
if len(events) < 10:
    raise SystemExit(f"only {len(events)} stories found")
election = datetime.date(2026, 11, 3)
parts = []
for d in sorted({e["d"] for e in events}, reverse=True):
    day = datetime.date.fromisoformat(d)
    n = (day - election).days
    stamp = "Election Day" if n == 0 else f"Day {n}"
    items = []
    for e in (x for x in events if x["d"] == d):
        cat = labels.get(e["cat"], e["cat"].title()) + (" · Still developing" if e["dev"] else "")
        links = "".join(f'<a href="{esc(u)}" target="_blank" rel="noopener">{esc(nm)}</a>' for nm, u in e["s"])
        items.append(f'<div class="entry" data-cat="{esc(e["cat"])}"><article class="item"><span class="cat">{esc(cat)}</span>'
                     f'<h3>{esc(e["h"])}</h3><p>{esc(e["p"])}</p><div class="src">{links}</div></article></div>')
    parts.append(f'<section class="day" data-day="{d}"><h2 class="stamp"><span class="dn">{stamp}</span>, '
                 f'{day.strftime("%a, %b")} {day.day}</h2><div class="items">{"".join(items)}</div></section>')
slot = '<div id="days"></div>'
if page.count(slot) != 1:
    raise SystemExit("timeline slot not found")
page = page.replace(slot, '<div id="days">' + "".join(parts) + '</div>', 1)
open(out, "w").write(page)
print(f"Story snapshot: {len(events)} stories")
PY
echo "Built docs/index.html"
