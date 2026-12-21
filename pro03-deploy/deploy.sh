#!/usr/bin/env bash
# Pro 3. Из WSL: bash deploy.sh
set -euo pipefail
cd "$(dirname "$0")"

PASSWORD="${ART_PASSWORD:?Задайте и экспортируйте ART_PASSWORD}"
ART_URL="http://localhost:8081/artifactory"
ROOT="myapp-local/myapp"

# 1. В children выбираем только папки с номерами X.Y.Z.
listing=$(curl.exe -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$ROOT/")
latest=$(printf '%s' "$listing" |
  python3 -c '
import json, re, sys
for item in json.load(sys.stdin)["children"]:
    if item["folder"] is True and re.fullmatch(r"/[0-9]+\.[0-9]+\.[0-9]+", item["uri"]):
        print(item["uri"][1:])
' | sort -V | tail -n 1)

if [[ -z "$latest" ]]; then
  echo "В $ROOT нет версий в формате X.Y.Z" >&2
  exit 1
fi
echo "Последняя версия: $latest"

# 2. Для curl.exe используем относительный путь на диске Windows.
work=$(mktemp -d ./.deploy-XXXXXXXX)
cleanup() {
  if [[ -d "$work/previous" && ! -e deploy ]]; then
    mv -T "$work/previous" deploy || { echo "Резервная копия: $work/previous" >&2; return 1; }
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
file="myapp-$latest.tar.gz"
curl.exe -fsS -u "admin:$PASSWORD" -o "$work/$file" "$ART_URL/$ROOT/$latest/$file"

# 3. Распаковываем два файла учебного приложения и сверяем версию до замены.
mkdir "$work/new"
tar -xzf "$work/$file" -C "$work/new" -- ./main.py ./VERSION
for name in main.py VERSION; do
  if [[ ! -f "$work/new/$name" || -L "$work/new/$name" ]]; then
    echo "Неверный тип файла: $name" >&2
    exit 1
  fi
done
actual=$(tr -d '\r' < "$work/new/VERSION")
if [[ "$actual" != "$latest" ]]; then
  echo "Ошибка: в архиве версия $actual, ожидалась $latest" >&2
  exit 1
fi

# 4. Переносим проверенное приложение в deploy.
if [[ -L deploy || ( -e deploy && ! -d deploy ) ]]; then
  echo "Путь deploy занят файлом или ссылкой" >&2
  exit 1
fi
if [[ -d deploy ]]; then
  mv -T deploy "$work/previous"
fi
mv -T "$work/new" deploy
echo "Развёрнута версия: $(cat deploy/VERSION)"
