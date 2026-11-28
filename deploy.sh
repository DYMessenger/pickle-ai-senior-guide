#!/usr/bin/env bash
# GitHub Pages 배포 스크립트 (저장소가 준비된 뒤 실행)
# 사용법: ./deploy.sh [owner/repo]   기본값: DYMessenger/pickle-ai-senior-guide
set -euo pipefail

REPO="${1:-DYMessenger/pickle-ai-senior-guide}"
OWNER="${REPO%%/*}"
NAME="${REPO##*/}"
SITE="https://$(echo "$OWNER" | tr '[:upper:]' '[:lower:]').github.io/${NAME}/"
DIR="$(cd "$(dirname "$0")" && pwd)"

echo "== 1) 저장소 접근 확인: $REPO"
gh api "repos/${REPO}" --jq '.full_name + " | private=" + (.private|tostring) + " | default_branch=" + .default_branch' \
  || { echo "!! 저장소에 접근할 수 없습니다. Pickle의 GitHub 연결에 이 저장소가 포함되어 있는지 확인이 필요합니다."; exit 1; }

echo "== 2) 파일 커밋 & 푸시"
cd "$DIR"
if [ ! -d .git ]; then git init -q; fi
git symbolic-ref HEAD refs/heads/main
git add -A
git -c user.name="DYMessenger" -c user.email="DYMessenger@users.noreply.github.com" \
    commit -qm "피클 AI 시니어 강의 자료 (2026-12-19)" || echo "(변경 없음)"
git remote remove origin 2>/dev/null || true
git remote add origin "https://github.com/${REPO}.git"
git push -u origin main

echo "== 3) GitHub Pages 활성화"
gh api -X POST "repos/${REPO}/pages" -f build_type=legacy -f 'source[branch]=main' -f 'source[path]=/' 2>&1 \
  | head -5 || echo "(이미 활성화되어 있거나 권한 오류일 수 있음 — 아래 상태 확인)"

echo "== 4) 빌드 상태 대기"
for i in $(seq 1 20); do
  ST=$(gh api "repos/${REPO}/pages" --jq '.status + " " + (.html_url // "")' 2>/dev/null || echo "pending")
  echo "  [$i] $ST"
  case "$ST" in *built*) break;; esac
  sleep 15
done

echo "== 5) 실제 접속 확인"
for U in "${SITE}" "${SITE}practice.html"; do
  CODE=$(curl -s -o /tmp/pages_check.html -w "%{http_code}" -L "$U" || echo "000")
  echo "  $U -> HTTP $CODE"
  [ "$CODE" = "200" ] && grep -o -m1 "<title>[^<]*</title>" /tmp/pages_check.html || true
done
echo "== 완료: $SITE"
