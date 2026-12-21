#!/usr/bin/env bash
# Pro 9. Запуск из WSL: bash pipeline.sh 1.3.0
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:?Использование: bash pipeline.sh <версия>}"

echo "=== Этап 1: публикация $VERSION ==="
bash ../pro02-publish/publish.sh "$VERSION"

echo "=== Этап 2: деплой ==="
bash ../pro03-deploy/deploy.sh

echo "=== Этап 3: проверка ==="
ACTUAL=$(tr -d '\r' < ../pro03-deploy/deploy/VERSION)
if [[ "$ACTUAL" == "$VERSION" ]]; then
  echo "OK: в продуктиве версия $ACTUAL"
else
  echo "Ошибка: запрошена версия $VERSION, развёрнута $ACTUAL" >&2
  exit 1
fi
