#!/bin/sh
# 1001 Nights Adventure - level editor (opens in your web browser; Ctrl+C stops it)
cd "$(dirname "$0")" || exit 1
exec sh 1001nights/editor.sh "$@"
