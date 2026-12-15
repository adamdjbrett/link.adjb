#!/usr/bin/env bash
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
site=https://link.adjb.co

# Cloudflare sometimes answers 403 to GitHub's runners. When it does, ask xmit
# for the same URL directly, so the deploy is still checked.
check_url() {
  local url=$1 expected=$2 actual status
  if actual=$(curl -sS -D "$work/headers" --connect-timeout 5 --max-time 10 -o "$work/body" \
    -w '%{http_code} %{redirect_url}' "$url"); then
    if [[ "$actual" == '403 ' && "${GITHUB_ACTIONS:-}" == true ]] && grep -iq '^cf-ray:' "$work/headers"; then
      echo "::warning::Cloudflare returned 403 for $url on this runner. Checking xmit directly."
      actual=$(curl -sS --connect-to "::${XMIT_TEAM:-268}.xmit.co:" --connect-timeout 5 --max-time 10 \
        -o "$work/body" -w '%{http_code} %{redirect_url}' "$url") || return 1
    fi
    if [[ "$actual" != "$expected" ]]; then
      echo "$url returned $actual (expected $expected)"
      return 1
    fi
  else
    status=$?
    case $status in
      35|60) echo "$url TLS failed (curl $status). Check the certificate for this hostname." ;;
      *) echo "$url could not be reached (curl $status)." ;;
    esac
    return 1
  fi
}

verify() {
  check_url "$site/next" '301 https://indigenousvalues.org/taking-on-the-doctrine-of-discovery-what-are-our-next-steps/' || return 1
  check_url "$site/cv" '301 https://adamdjbrett.com/cv' || return 1
  check_url "$site/pew" '301 https://www.pewresearch.org/quiz/u-s-religious-knowledge-quiz/' || return 1
  check_url "$site/ll" '301 https://youtu.be/I3xEH8Vorcw?si=84goXTddQ64_Hn5s' || return 1
  check_url "$site/gfm" '301 https://goodfaithmedia.org/432273-2/' || return 1
  check_url "$site/docd" '301 https://goodfaithmedia.org/doctrine-of-christian-discovery/' || return 1
  check_url "$site/intro" '301 https://canopyforum.org/2023/03/10/introduction-to-the-200-years-of-johnson-v-mintosh-law-religion-and-native-american-lands-series/' || return 1
  check_url "$site/however" '301 https://canopyforum.org/2023/03/23/however-extravagant-the-pretensions-of-johnson-v-mintosh/' || return 1
  check_url "$site/10" '301 https://goodfaithmedia.org/louisianas-ten-commandment-truthiness/' || return 1
  check_url "$site/4030" '301 https://open.spotify.com/playlist/4JmEdZ43MSvqUoVF3CNndO?si=-aTdnyvYTlKo1r7vcCgrqg' || return 1
  check_url "$site/punk" '301 https://open.spotify.com/playlist/3sEKRuEb7GUEs1n1TRfSd1?si=fe2RarKeR_6zg-tYK3Ld5Q&pi=u-ogh1vhQ2TTKu' || return 1
  check_url "$site/" '301 https://adamdjbrett.com/' || return 1
}

for attempt in {1..12}; do
  if verify; then
    echo "Verified $site and public routing."
    exit 0
  fi
  if (( attempt < 12 )); then sleep 10; fi
done
echo '::error::Public checks failed. Inspect DNS and TLS, then rerun verification without uploading.'
exit 1
