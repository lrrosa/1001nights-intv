#!/bin/sh
# 1001 Nights Adventure - level editor (opens in your web browser)
cd "$(dirname "$0")" || exit 1
# release packages bring their own Python (../python)
PY=python3
[ -x ../python/bin/python3 ] && PY=../python/bin/python3
exec "$PY" editor/server.py "$@"
