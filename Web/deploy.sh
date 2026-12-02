#!/bin/zsh
# Publishes Cafe's pages, its payment endpoints and the installer to mainlab.es.
#
#   Web/deploy.sh --check    lists what would change on the server and changes nothing
#   Web/deploy.sh            publishes
#
# The server's webroot is the source of truth for mainlab.es and holds many other things,
# so this only ever adds or replaces Cafe's own files (rsync without --delete), after
# saving a copy of whatever it is about to replace in /home/main/backups. Never git there.
#
# What is NOT here, on purpose: the Stripe secrets. They are created in the Stripe
# dashboard and written straight to the server, to files only the site's user can read:
#   /home/main/data/cafe/stripe.key            restricted key (Checkout Sessions: write)
#   /home/main/data/cafe/stripe-webhook.key    signing secret of /api/cafe-webhook.php
# Until stripe.key and Cafe.dmg are both there, the Buy button answers "the payment could
# not be opened" and nothing can be bought.
set -euo pipefail

web="${0:A:h}"
host="${MAINLAB_HOST:-main}"
webroot="/home/main/public_html"
data="/home/main/data/cafe"
dmg="$web/../Cafe.dmg"
check=false
[[ "${1:-}" == "--check" ]] && check=true

say() { print -P "%F{cyan}▸ $1%f"; }
fail() { print -P "%F{red}✘ $1%f" >&2; exit 1; }

say "Building the pages"
python3 "$web/build.py" >/dev/null
site="$web/site"
[[ -f "$site/cafe/index.html" ]] || fail "the build produced no page"
for script in "$site"/api/*.php; do php -l "$script" >/dev/null || fail "syntax error in $script"; done

files=("${(@f)$(cd "$site" && find . -type f | sed 's|^\./||' | sort)}")
# The site's own pages that sitewide.py edits in place (footers, the tools list, the home's data).
linked=(index.html servicios/index.html productos/index.html trabajos/index.html contacto/index.html
        ca/index.html ca/serveis/index.html ca/productes/index.html ca/treballs/index.html ca/contacte/index.html
        en/index.html en/services/index.html en/products/index.html en/work/index.html en/contact/index.html)

if $check; then
  say "What would change on $host (nothing is changed)"
  rsync -rlt --dry-run --itemize-changes --checksum "$site/" "$host:$webroot/" | grep -v '^\.' || print "  the pages are already up to date"
  if [[ -f "$dmg" ]]; then
    remote=$(ssh "$host" "sha256sum $data/Cafe.dmg 2>/dev/null | cut -d' ' -f1" || true)
    [[ "$remote" == "$(shasum -a 256 "$dmg" | cut -d' ' -f1)" ]] && print "  Cafe.dmg is already the same" || print "  Cafe.dmg would be uploaded"
  fi
  ssh "$host" "for f in stripe.key stripe-webhook.key Cafe.dmg; do [ -s $data/\$f ] && echo \"  $data/\$f: present\" || echo \"  $data/\$f: MISSING\"; done"
  say "Links to Cafe from the rest of the site"
  ssh "$host" "python3 - $webroot --check" < "$web/sitewide.py"
  exit 0
fi

stamp=$(date +%Y%m%d-%H%M%S)
say "Saving what is about to be replaced (/home/main/backups/cafe-web-$stamp.tgz)"
print -l "${files[@]}" "${linked[@]}" | ssh "$host" "cd $webroot && mkdir -p /home/main/backups && tar czf /home/main/backups/cafe-web-$stamp.tgz --ignore-failed-read -T - sitemap.xml 2>/dev/null; true"

say "Private folder for the installer, the purchases and the secrets"
ssh "$host" "install -d -m 0700 -o main -g main $data"
if [[ -f "$dmg" ]]; then
  xcrun stapler validate "$dmg" >/dev/null 2>&1 || fail "Cafe.dmg is not notarized and stapled: run Scripts/release-dmg.sh"
  say "Uploading Cafe.dmg"
  rsync -t --chmod=F0640 --chown=main:main "$dmg" "$host:$data/Cafe.dmg.new"
  ssh "$host" "mv -f $data/Cafe.dmg.new $data/Cafe.dmg"
fi

say "Publishing the pages"
rsync -rlt --checksum --chmod=D0755,F0644 --chown=main:main "$site/" "$host:$webroot/"

say "Linking to Cafe from the rest of the site"
ssh "$host" "python3 - $webroot" < "$web/sitewide.py"

say "Listing Cafe in the sitemap"
ssh "$host" "python3 - $webroot/sitemap.xml" <<'PY'
import datetime, re, sys
path = sys.argv[1]
xml = open(path, encoding="utf-8").read()
pages = {"es": "https://mainlab.es/cafe/", "ca": "https://mainlab.es/ca/cafe/", "en": "https://mainlab.es/en/cafe/"}
today = datetime.date.today().isoformat()
links = "".join(f'    <xhtml:link rel="alternate" hreflang="{lang}" href="{url}"/>\n' for lang, url in pages.items())
links += f'    <xhtml:link rel="alternate" hreflang="x-default" href="{pages["es"]}"/>\n'
added = 0
for url in pages.values():
    if f"<loc>{url}</loc>" in xml:
        xml = re.sub(r"(<loc>" + re.escape(url) + r"</loc>\s*<lastmod>)[^<]*", r"\g<1>" + today, xml)
        continue
    entry = f"  <url>\n    <loc>{url}</loc>\n    <lastmod>{today}</lastmod>\n{links}  </url>\n"
    xml = xml.replace("</urlset>", entry + "</urlset>")
    added += 1
open(path, "w", encoding="utf-8").write(xml)
print(f"  sitemap: {added} added, {len(pages) - added} refreshed")
PY

say "Checking the live site"
ok=true
expect() { # url, wanted code
  code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 15 "$1")
  [[ "$code" == "$2" ]] && print "  $code  $1" || { print -P "%F{red}  $code  $1 (wanted $2)%f"; ok=false; }
}
expect https://mainlab.es/cafe/ 200
expect https://mainlab.es/ca/cafe/ 200
expect https://mainlab.es/en/cafe/ 200
expect https://mainlab.es/cafe/gracias/ 200
expect "https://mainlab.es/_home/cafe-store.$(sed -n 's/^STAMP = "\(.*\)"/\1/p' "$web/build.py").css" 200
expect https://mainlab.es/api/_cafe.php 404
expect https://mainlab.es/api/cafe-webhook.php 405
expect "https://mainlab.es/api/cafe-order.php?session_id=x" 400
expect "https://mainlab.es/api/cafe-download.php?t=x" 404
ssh "$host" "for f in stripe.key stripe-webhook.key Cafe.dmg; do [ -s $data/\$f ] && echo \"  $data/\$f: present\" || echo \"  $data/\$f: MISSING\"; done"
$ok || fail "something on the live site is not as expected"
print -P "%F{green}✔ published: https://mainlab.es/cafe/%f"
