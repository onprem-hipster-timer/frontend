#!/usr/bin/env bash
# 앱(Flutter)을 빌드한 build/web에 웹 페이지(site/) 빌드를 덮어써 배포할 폴더 하나로 합친다.
# 인자는 flutter build web에 그대로 넘긴다.
#   tool/build_web.sh --release
set -euo pipefail
cd "$(dirname "$0")/.."

if command -v fvm &> /dev/null; then
  fvm flutter build web "$@"
else
  flutter build web "$@"
fi
(cd site && pnpm install --frozen-lockfile && pnpm build)
cp -R site/build/. build/web/
