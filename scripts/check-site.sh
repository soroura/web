#!/bin/sh
# Static checks on a built site directory. The CI gate before any deploy.
#
#     sh scripts/check-site.sh build/release/site
#
# Fails on: a page without <title>, a local href/src pointing at a file that is
# not in the release, pages disagreeing on the style.css?v= cache-buster, or an
# article (note-*.html) that visitors cannot reach from Home and Writing.

set -eu

SITE="${1:?usage: check-site.sh <site-dir>}"
[ -d "$SITE" ] || { echo "Not a directory: $SITE"; exit 1; }
cd "$SITE"

errors=0
fail() { echo "  FAIL: $*"; errors=$((errors + 1)); }

echo "-> Checking pages in $SITE"
for page in *.html; do
  grep -q '<title>' "$page" || fail "$page has no <title>"

  for ref in $(grep -oE '(href|src)="[^"]*"' "$page" | sed -E 's/^(href|src)="//; s/"$//'); do
    case "$ref" in
      http:*|https:*|mailto:*|tel:*|data:*|javascript:*|//*|'#'*|'') continue ;;
    esac
    path=${ref%%#*}
    path=${path%%\?*}
    path=${path#/}
    [ -n "$path" ] || path=index.html
    case "$path" in */) path="${path}index.html" ;; esac
    [ -e "$path" ] || fail "$page links to missing file: $ref"
  done
done

# Cloudflare caches style.css for hours; every page must request the same ?v=
versions=$(grep -ohE 'style\.css\?v=[0-9]+' *.html | sort -u)
nversions=$(printf '%s\n' "$versions" | grep -c . || true)
if [ "$nversions" -gt 1 ]; then
  fail "pages use different stylesheet versions: $(echo $versions)"
fi

# Every article must be reachable: a card on Home and on Writing, and a sitemap
# entry. The newest article (first card on Writing) must also be the first
# article link on Home, which is the "New:" line under the hero buttons.
for note in note-*.html; do
  [ -e "$note" ] || continue
  for list in index.html writing.html; do
    grep -qE "<h3><a href=\"$note\"" "$list" || fail "$note has no card on $list"
  done
  grep -q "/$note<" sitemap.xml || fail "$note is not in sitemap.xml"
done
first_note() { grep -oE 'href="note-[^"#]*' "$1" | head -1 | sed 's/^href="//'; }
if [ "$(first_note index.html)" != "$(first_note writing.html)" ]; then
  fail "newest article differs: Home starts with $(first_note index.html), Writing with $(first_note writing.html)"
fi

if [ "$errors" -gt 0 ]; then
  echo "Site check failed with $errors error(s)"
  exit 1
fi
echo "Site check passed ($(ls *.html | wc -l | tr -d ' ') pages, ${versions:-no versioned stylesheet})"
