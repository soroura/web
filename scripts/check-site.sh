#!/bin/sh
# Static checks on a built site directory. The CI gate before any deploy.
#
#     sh scripts/check-site.sh build/release/site
#
# Fails on: a page without <title>, a local href/src pointing at a file that is
# not in the release, pages disagreeing on the style.css?v= cache-buster, or an
# article (note-*.html) that visitors cannot reach from Home and Writing. Also
# fails on missing search and sharing basics (title, description, canonical,
# sharing image, structured data, image alt text and size).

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

# Search and sharing basics, on every page except pure redirect pages.
attr() { sed -n "s|.*$2 content=\"\([^\"]*\)\".*|\1|p" "$1" | head -1; }
for page in *.html; do
  if grep -q 'http-equiv="refresh"' "$page"; then continue; fi
  url="https://soroura.org/$page"
  [ "$page" = index.html ] && url="https://soroura.org/"
  title=$(sed -n 's|.*<title>\(.*\)</title>.*|\1|p' "$page" | head -1)
  desc=$(attr "$page" 'name="description"')
  [ "${#title}" -ge 25 ] && [ "${#title}" -le 65 ] || fail "$page title is ${#title} characters (25 to 65)"
  [ "${#desc}" -ge 70 ] && [ "${#desc}" -le 165 ] || fail "$page description is ${#desc} characters (70 to 165)"
  grep -qF "<link rel=\"canonical\" href=\"$url\">" "$page" || fail "$page canonical link is not $url"
  grep -qF "<loc>$url</loc>" sitemap.xml || fail "$page is not in sitemap.xml"
  [ "$(grep -o '<h1' "$page" | wc -l | tr -d ' ')" = 1 ] || fail "$page must have exactly one h1"
  for tag in og:title og:description og:type og:url og:image og:image:alt; do
    [ -n "$(attr "$page" "property=\"$tag\"")" ] || fail "$page has no $tag"
  done
  grep -q 'name="twitter:card"' "$page" || fail "$page has no twitter:card"
  share=$(attr "$page" 'property="og:image"')
  [ -e "${share#https://soroura.org/}" ] || fail "$page sharing image does not exist: $share"
  if grep -oE '<img [^>]*>' "$page" | grep -vE 'alt="[^"]+"' | grep -q .; then fail "$page has an image without alt text"; fi
  if grep -oE '<img [^>]*>' "$page" | grep -vE 'width="[0-9]+" height="[0-9]+"' | grep -q .; then fail "$page has an image without width and height"; fi
  case "$page" in
    note-*) for key in '"BlogPosting"' '"headline"' '"datePublished"' '"author"'; do
              grep -q "$key" "$page" || fail "$page structured data has no $key"
            done ;;
  esac
done
for key in title description; do
  dup=$(for page in *.html; do
    if [ "$key" = title ]; then sed -n 's|.*<title>\(.*\)</title>.*|\1|p' "$page"; else attr "$page" 'name="description"'; fi
  done | sort | uniq -d)
  [ -z "$dup" ] || fail "two pages share the same $key: $dup"
done
for image in *.jpg *.jpeg *.png *.webp; do
  [ -e "$image" ] || continue
  [ "$(wc -c < "$image")" -le 409600 ] || fail "$image is over 400 KB; compress it"
done

if [ "$errors" -gt 0 ]; then
  echo "Site check failed with $errors error(s)"
  exit 1
fi
echo "Site check passed ($(ls *.html | wc -l | tr -d ' ') pages, ${versions:-no versioned stylesheet})"
