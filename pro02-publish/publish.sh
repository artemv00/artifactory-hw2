#!/usr/bin/env bash
# Pro 2. Запуск из WSL: bash publish.sh 1.1.0
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:?Укажите версию, например 1.1.0}"
PASSWORD="${ART_PASSWORD:?Задайте и экспортируйте ART_PASSWORD}"
ART_URL="http://localhost:8081/artifactory"
REPO="myapp-local"
ART_NAME="myapp-$VERSION.tar.gz"

# 1. Проверяем, что исходники относятся к запрошенной версии.
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Ожидается номер версии в формате X.Y.Z" >&2
  exit 1
fi
if [[ ! -f myapp/main.py || ! -f myapp/VERSION ]]; then
  echo "В папке myapp нужны main.py и VERSION" >&2
  exit 1
fi
ACTUAL=$(tr -d '\r' < myapp/VERSION)
if [[ "$ACTUAL" != "$VERSION" ]]; then
  echo "Запрошена версия $VERSION, в myapp/VERSION указана $ACTUAL" >&2
  exit 1
fi

# 2. Упаковываем приложение и отправляем архив методом PUT.
tar -czf "$ART_NAME" -C myapp .
URL="$ART_URL/$REPO/myapp/$VERSION/$ART_NAME"
CODE=$(curl.exe -sS -u "admin:$PASSWORD" -o NUL -w '%{http_code}' \
  -T "$ART_NAME" "$URL") || { echo "Ошибка соединения при загрузке" >&2; exit 1; }

if [[ "$CODE" != "201" ]]; then
  echo "Ошибка публикации: HTTP $CODE" >&2
  exit 1
fi
echo "Опубликовано: $REPO/myapp/$VERSION/$ART_NAME (HTTP $CODE)"

# 3. Скачиваем копию в текущий каталог на диске Windows и сравниваем SHA-256.
COPY=$(mktemp ./check-XXXXXXXX.tar.gz)
trap 'rm -f -- "$COPY"' EXIT
curl.exe -fsS -u "admin:$PASSWORD" -o "$COPY" "$URL"
LOCAL_SUM=$(shasum -a 256 "$ART_NAME" | cut -d' ' -f1)
REMOTE_SUM=$(shasum -a 256 "$COPY" | cut -d' ' -f1)
if [[ "$LOCAL_SUM" != "$REMOTE_SUM" ]]; then
  echo "Ошибка проверки: SHA-256 не совпадают" >&2
  exit 1
fi
echo "SHA-256 совпадают: $LOCAL_SUM"
