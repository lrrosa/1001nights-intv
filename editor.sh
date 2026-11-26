#!/bin/sh
# 1001 Nights Adventure - level editor (opens in your web browser)
cd "$(dirname "$0")" || exit 1
exec python3 editor/server.py "$@"
