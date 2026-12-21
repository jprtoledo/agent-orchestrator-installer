#!/usr/bin/env bash
# Render the README images: CHROME=<chromium binary> docs/images/src/render.sh   (needs the Inter font)
set -euo pipefail
cd "$(dirname "$0")"
for i in hero:600 respostas:730 equipe:680; do
  "${CHROME:-chromium}" --headless --no-sandbox --hide-scrollbars --force-device-scale-factor=2 \
    --window-size="1280,${i#*:}" --screenshot="$PWD/../${i%:*}.png" "file://$PWD/${i%:*}.html" 2>/dev/null
done
