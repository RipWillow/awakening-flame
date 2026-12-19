#!/bin/bash
# Full release: smoke + touch tests, web export, docs/ refresh, commit, push, wait for Pages, verify 200s.
# usage: tools/release.sh "commit message"
set -e
cd "$(dirname "$0")/.."
GODOT=$(command -v godot || echo /workspace/tools/godot-4.8/Godot_v4.8-stable_linux.x86_64)
timeout 300 "$GODOT" --headless --path . -- --smoke > /tmp/rel_smoke.log 2>&1 || { echo "SMOKE FAILED"; grep -E "FAIL|SCRIPT ERROR" /tmp/rel_smoke.log | head; exit 1; }
echo "smoke: $(grep -c 'ok  ' /tmp/rel_smoke.log) ok, $(grep -o 'failures: [0-9]*' /tmp/rel_smoke.log)"
timeout 200 "$GODOT" --headless --path . -- --touchtest > /tmp/rel_touch.log 2>&1 || { echo "TOUCH FAILED"; grep -E "FAIL|SCRIPT ERROR" /tmp/rel_touch.log | head; exit 1; }
echo "touch: $(grep -c 'ok  ' /tmp/rel_touch.log) ok, $(grep -o 'failures: [0-9]*' /tmp/rel_touch.log)"
"$GODOT" --headless --path . --export-release "Web" export/web/index.html > /tmp/rel_export.log 2>&1
ls -la export/web/index.pck export/web/index.wasm | awk '{print $5, $9}'
./deploy.sh
git add -A
git commit -qm "$1"
git push -q origin main
H=$(git rev-parse HEAD)
for i in $(seq 1 60); do s=$(gh api repos/RipWillow/awakening-flame/pages/builds/latest --jq '.status+" "+.commit'); [ "$s" = "built $H" ] && break; sleep 8; done
echo "pages: $s"
for f in "" index.js index.pck index.wasm; do curl -s -o /dev/null -w "$f %{http_code} %{size_download}\n" -H "Accept-Encoding: gzip" "https://ripwillow.github.io/awakening-flame/$f?v=$H"; done
echo "commit $H"
