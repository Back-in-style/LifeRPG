#!/usr/bin/env bash
# 웹 미리보기: 웹 빌드 후 포트(기본 8080)로 서빙. 코드를 바꾸면 다시 실행.
#   tool/serve_web.sh [포트]
set -e
PORT="${1:-8080}"
cd "$(dirname "$0")/.."
export PATH="$PATH:$HOME/flutter/bin"
flutter build web --release --no-wasm-dry-run >/dev/null
pkill -f "http.server $PORT" 2>/dev/null || true
pkill -f "no_cache_server.py $PORT" 2>/dev/null || true
# 빌드해 둔 APK가 있으면 같은 주소로 내려받을 수 있게 둔다: <주소>/liferpg-debug.apk
APK=build/app/outputs/flutter-apk/app-debug.apk
[ -f "$APK" ] && cp "$APK" build/web/liferpg-debug.apk
# 휴대폰용 작은 release APK (~25MB): flutter build apk --release --split-per-abi --target-platform android-arm64
APK_ARM=build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
[ -f "$APK_ARM" ] && cp "$APK_ARM" build/web/liferpg-arm64.apk
if [ -n "$CODESPACE_NAME" ]; then
  echo "미리보기: https://$CODESPACE_NAME-$PORT.$GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN"
else
  echo "미리보기: http://localhost:$PORT"
fi
# 캐시 금지 헤더를 붙여 서빙 (안 그러면 브라우저가 예전 main.dart.js를 계속 씀)
exec python3 tool/no_cache_server.py "$PORT" build/web
