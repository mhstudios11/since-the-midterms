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
  printf '\n</body>\n</html>\n'
} > docs/index.html
mkdir -p docs/assets
cp assets/* docs/assets/
touch docs/.nojekyll
echo "Built docs/index.html"
