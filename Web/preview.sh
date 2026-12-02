#!/bin/zsh
# Serves Cafe's pages on http://127.0.0.1:8177 the way mainlab.es would, with a stand-in
# for Stripe on :8178 (preview/stripe-stub.php): the whole purchase can be walked through
# without Stripe, without the server and without sending mail.
#
#   Web/preview.sh        then open http://127.0.0.1:8177/cafe/
#
# The site's own styles and fonts come from the last local build of mainlab.es; the
# emails Cafe would send are written to $work/mail.log.
set -euo pipefail

web="${0:A:h}"
site_build="${MAINLAB_DIST:-$web/../../some_webs/sites/10-mainlab/dist}"
work="${TMPDIR:-/tmp}/cafe-web-preview"

python3 "$web/build.py" >/dev/null
rm -rf "$work"
mkdir -p "$work/root" "$work/data" "$work/stub"
[[ -d "$site_build/_home" ]] && cp -R "$site_build/_home" "$work/root/_home"
cp -R "$web/site/." "$work/root/"
cp "$web/preview/_lib.php" "$work/root/api/_lib.php"
cp "$web/preview/_stub-pay.php" "$work/root/_stub-pay.php"
print -n "sk_test_preview" > "$work/data/stripe.key"
print -n "whsec_preview" > "$work/data/stripe-webhook.key"
if [[ -f "$web/../Cafe.dmg" ]]; then cp "$web/../Cafe.dmg" "$work/data/Cafe.dmg"; else print "not a real installer" > "$work/data/Cafe.dmg"; fi

export CAFE_DATA_DIR="$work/data" CAFE_ORIGIN="http://127.0.0.1:8177" CAFE_STRIPE_API="http://127.0.0.1:8178"
export CAFE_MAIL_LOG="$work/mail.log" CAFE_STUB_DIR="$work/stub"
# The stand-in answers the site's own calls, so each server needs more than one worker.
export PHP_CLI_SERVER_WORKERS=4

php -S 127.0.0.1:8178 "$web/preview/stripe-stub.php" >"$work/stub.log" 2>&1 &
stub=$!
trap "kill $stub 2>/dev/null" EXIT INT TERM
print "Cafe preview: http://127.0.0.1:8177/cafe/   (data, mail and logs in $work)"
php -S 127.0.0.1:8177 -t "$work/root"
