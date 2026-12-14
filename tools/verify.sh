#!/usr/bin/env bash
#
# tools/verify.sh - acceptance gate for this repository.
#
# Usage: bash tools/verify.sh            # local checks only
#        bash tools/verify.sh --remote   # local checks + post-push remote checks
#
# Bash 3.2 compatible. Uses only macOS built-ins plus curl, shasum, awk, sed,
# grep, and (when available) gh. No jq, no installs.
#
# Upstream files at the pinned SHA are fetched fresh: raw.githubusercontent.com
# URLs first try `gh api --cache 0` (fast, authenticated, explicitly no local
# cache), then fall back to the curl retry loop. No cached copies are used.
#
# Secret-scan exclusion policy (check 5): the scan covers every file in the repo
# except (a) .git/ - VCS internals, (b) .audit/ - local audit trail, not a
# deliverable, and (c) tools/verify.sh itself - this scanner has to contain the
# literal text it searches for. No other path is excluded and no pattern is
# weakened to silence a hit.

set -u

PINNED_SHA="0a7e681e52d45436846fd182ca728e7d5b5f7435"
UPSTREAM_SLUG="cursor/plugins"
RAW_UPSTREAM="https://raw.githubusercontent.com/${UPSTREAM_SLUG}/${PINNED_SHA}"
REMOTE_SLUG="huntingrin/requirement-polish-skills"
RAW_REMOTE="https://raw.githubusercontent.com/${REMOTE_SLUG}/main"
UA="Mozilla/5.0 (compatible; requirement-polish-skills-verify)"

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd) || exit 1
cd "${SCRIPT_DIR}/.." || exit 1
REPO_ROOT=$(pwd)

REMOTE_MODE=0
for arg in "$@"; do
  case "$arg" in
    --remote) REMOTE_MODE=1 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) printf 'unknown option: %s\n' "$arg"; exit 2 ;;
  esac
done

FAILS=0
_pass() { printf 'PASS %s\n' "$1"; }
_fail() { printf 'FAIL %s\n' "$1"; FAILS=$((FAILS + 1)); }

TMP_RUN=$(mktemp -d 2>/dev/null) || { printf 'FAIL cannot create temp dir\n'; exit 1; }
_cleanup() { rm -rf "$TMP_RUN"; }
trap _cleanup EXIT HUP INT TERM

# Retry loop kept in shell rather than via curl's --retry flags so the script
# also works with older curl builds; a transient network error must not become
# a false FAIL, and a persistent one must still FAIL.
_TRY_MAX=4

_fetch() { # url dest
  # raw.githubusercontent.com first: gh api --cache 0 bypasses the slow raw CDN
  # path and never reads gh's local HTTP cache. Falls through to curl on failure.
  case "$1" in
    https://raw.githubusercontent.com/*)
      _raw_rest=${1#https://raw.githubusercontent.com/}
      _raw_owner=${_raw_rest%%/*}
      _raw_rest=${_raw_rest#*/}
      _raw_repo=${_raw_rest%%/*}
      _raw_rest=${_raw_rest#*/}
      _raw_ref=${_raw_rest%%/*}
      _raw_path=${_raw_rest#*/}
      if command -v gh >/dev/null 2>&1; then
        if gh api "repos/${_raw_owner}/${_raw_repo}/contents/${_raw_path}?ref=${_raw_ref}" \
             --cache 0 -H "Accept: application/vnd.github.raw" > "$2" 2>/dev/null; then
          if [ -s "$2" ]; then return 0; fi
        fi
      fi
      ;;
  esac
  _attempt=1
  while [ "$_attempt" -le "$_TRY_MAX" ]; do
    if curl -fsSL --connect-timeout 15 --max-time 40 -A "$UA" "$1" -o "$2" 2>/dev/null; then
      return 0
    fi
    _attempt=$((_attempt + 1))
    if [ "$_attempt" -le "$_TRY_MAX" ]; then sleep 1; fi
  done
  return 1
}

_http_code() { # url -> prints the last observed HTTP status code
  _attempt=1
  _code_seen="000"
  while [ "$_attempt" -le "$_TRY_MAX" ]; do
    _code_seen=$(curl -L -s -o /dev/null -w '%{http_code}' --connect-timeout 15 --max-time 40 -A "$UA" "$1" 2>/dev/null)
    _code_seen=${_code_seen:-000}
    if [ "$_code_seen" = "200" ]; then
      printf '%s' "$_code_seen"
      return 0
    fi
    _attempt=$((_attempt + 1))
    if [ "$_attempt" -le "$_TRY_MAX" ]; then sleep 1; fi
  done
  printf '%s' "$_code_seen"
  return 1
}

_sha() { shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'; }

_fm_field() { # file field  -> value on the line "field: value" inside leading YAML frontmatter
  awk -v want="$2" '
    NR == 1 {
      if ($0 ~ /^---[ \t]*$/) { infm = 1; next }
      exit 1
    }
    infm && $0 ~ /^---[ \t]*$/ { exit 0 }
    infm {
      n = index($0, ":")
      if (n > 1) {
        k = substr($0, 1, n - 1)
        gsub(/[ \t]+$/, "", k)
        if (k == want) {
          v = substr($0, n + 1)
          sub(/^[ \t]+/, "", v)
          sub(/[ \t]+$/, "", v)
          print v
          exit 0
        }
      }
    }
  ' "$1"
}

_fm_value() { # file field -> unquoted value
  _fm_field "$1" "$2" | sed -e 's/^"//' -e 's/"$//'
}

printf 'repo: %s\n' "$REPO_ROOT"
printf 'pinned upstream commit: %s\n\n' "$PINNED_SHA"

# ---------------------------------------------------------------- check 1
# LICENSE + the three English skill files are byte-identical to upstream at SHA.
_check_upstream_copy() { # local_path remote_path label
  local_path=$1
  remote_path=$2
  label=$3
  if [ ! -f "$local_path" ]; then
    _fail "$label missing at $local_path"
    return
  fi
  snapshot="$TMP_RUN/upstream_$(printf '%s' "$remote_path" | tr '/' '_')"
  if ! _fetch "${RAW_UPSTREAM}/${remote_path}" "$snapshot"; then
    _fail "$label could not be downloaded from upstream @${PINNED_SHA}"
    return
  fi
  local_hash=$(_sha "$local_path")
  upstream_hash=$(_sha "$snapshot")
  if [ -n "$local_hash" ] && [ "$local_hash" = "$upstream_hash" ]; then
    _pass "$label sha256 matches upstream @${PINNED_SHA} (${local_hash})"
  else
    _fail "$label sha256 mismatch (local=${local_hash:-none} upstream=${upstream_hash:-none})"
  fi
}

_check_upstream_copy "LICENSE" "pstack/LICENSE" "LICENSE"
for _s in in-your-own-words reframe sharpen; do
  _check_upstream_copy "skills/${_s}/SKILL.md" "pstack/skills/${_s}/SKILL.md" "skills/${_s}/SKILL.md"
done

# ---------------------------------------------------------------- checks 2 & 3
# Frontmatter, names, descriptions; then uniqueness across all six skills.
: > "$TMP_RUN/names.tsv"

_record_name() { # name file
  if [ -n "$1" ]; then
    printf '%s\t%s\n' "$1" "$2" >> "$TMP_RUN/names.tsv"
  fi
}

for _s in in-your-own-words reframe sharpen; do
  _en="skills/${_s}/SKILL.md"
  if [ -f "$_en" ]; then
    _en_name=$(_fm_value "$_en" name)
    if [ "$_en_name" = "$_s" ]; then
      _pass "frontmatter name is '${_s}' in ${_en}"
    else
      _fail "frontmatter name in ${_en} is '${_en_name}', expected '${_s}'"
    fi
    _record_name "$_en_name" "$_en"
  fi

  _zh="skills/${_s}-zh/SKILL.md"
  _want="${_s}-zh"
  if [ ! -f "$_zh" ]; then
    _fail "missing ${_zh}"
    continue
  fi

  if [ "$(sed -n '1p' "$_zh")" = "---" ]; then
    _pass "${_zh} starts with YAML frontmatter"
  else
    _fail "${_zh} does not start with YAML frontmatter delimiter"
  fi

  _zh_name=$(_fm_value "$_zh" name)
  if [ "$_zh_name" = "$_want" ]; then
    _pass "frontmatter name is '${_want}' in ${_zh}"
  else
    _fail "frontmatter name in ${_zh} is '${_zh_name}', expected '${_want}'"
  fi
  _record_name "$_zh_name" "$_zh"

  _zh_desc=$(_fm_value "$_zh" description)
  if [ -n "$_zh_desc" ]; then
    _pass "${_zh} has a non-empty description"
  else
    _fail "${_zh} has an empty description"
  fi
done

_name_total=$(cut -f1 "$TMP_RUN/names.tsv" | sort -u | wc -l | tr -d ' ')
if [ "$_name_total" = "6" ]; then
  _pass "all six skill names are distinct (${_name_total} unique)"
else
  _fail "expected 6 distinct skill names, found ${_name_total}"
fi
_dupes=$(cut -f1 "$TMP_RUN/names.tsv" | sort | uniq -d | tr '\n' ' ')
if [ -n "$(printf '%s' "$_dupes" | tr -d ' ')" ]; then
  _fail "duplicate skill names: ${_dupes}"
else
  _pass "no duplicate skill names"
fi

# ---------------------------------------------------------------- check 4
# Provenance inside every Chinese file, and in README.
for _s in in-your-own-words reframe sharpen; do
  _zh="skills/${_s}-zh/SKILL.md"
  [ -f "$_zh" ] || continue

  if grep -q 'github.com/cursor/plugins' "$_zh"; then
    _pass "${_zh} cites the upstream repository"
  else
    _fail "${_zh} does not cite github.com/cursor/plugins"
  fi

  if grep -q "$PINNED_SHA" "$_zh"; then
    _pass "${_zh} cites the pinned commit"
  else
    _fail "${_zh} does not cite the pinned commit ${PINNED_SHA}"
  fi

  if grep -q '改编' "$_zh"; then
    _pass "${_zh} states it is an adaptation"
  else
    _fail "${_zh} does not contain 改编"
  fi
done

if [ ! -f "README.md" ]; then
  _fail "missing README.md"
else
  for _needle in poteto "Lauren Tan" "github.com/cursor/plugins" "$PINNED_SHA"; do
    if grep -qF "$_needle" "README.md"; then
      _pass "README.md mentions ${_needle}"
    else
      _fail "README.md does not mention ${_needle}"
    fi
  done
fi

# ---------------------------------------------------------------- check 5
# Secret scan. Exclusions per the policy at the top of this file.
_SCAN_RE='(^|[^A-Za-z0-9_-])(ghp_|github_pat_|sk-)|(^|[^A-Za-z0-9_-])(token|key|password)([^A-Za-z0-9_-]|$)|BEGIN [A-Z ]*PRIVATE KEY'
_scan_hits=$(find . -type f \
  ! -path './.git/*' \
  ! -path './.audit/*' \
  ! -path './tools/verify.sh' \
  -exec grep -E -i -n -e "$_SCAN_RE" {} + 2>/dev/null)
if [ -z "$_scan_hits" ]; then
  _pass "secret scan clean (excluding .git/, .audit/, tools/verify.sh by policy)"
else
  _fail "secret scan found candidate secrets:"
  printf '%s\n' "$_scan_hits" | sed -e 's/^/      /'
fi

# ---------------------------------------------------------------- check 6
# Every https:// link in README.md must answer 200.
if [ -f "README.md" ]; then
  _links=$(grep -o -E 'https://[A-Za-z0-9._~:/?#@!$&*+,;=%()-]+' "README.md" \
    | sed -e 's/[.,;:)]*$//' \
    | sort -u)
  _link_count=0
  for _url in $_links; do
    _link_count=$((_link_count + 1))
    _code=$(_http_code "$_url")
    if [ "$_code" = "200" ]; then
      _pass "README link ${_url} -> HTTP ${_code}"
    else
      _fail "README link ${_url} -> HTTP ${_code:-no-response}"
    fi
  done
  if [ "$_link_count" -eq 0 ]; then
    _fail "README.md contains no https:// links"
  fi
fi

# ---------------------------------------------------------------- remote mode
if [ "$REMOTE_MODE" -eq 1 ]; then
  printf '\n-- remote checks --\n'
  _repo_json=$(gh repo view "$REMOTE_SLUG" --json visibility,url,defaultBranchRef 2>/dev/null | tr -d '\n')
  if [ -z "$_repo_json" ]; then
    _fail "gh repo view ${REMOTE_SLUG} returned nothing"
  else
    _vis=$(printf '%s' "$_repo_json" | sed -n 's/.*"visibility":"\([^"]*\)".*/\1/p')
    _url=$(printf '%s' "$_repo_json" | sed -n 's/.*"url":"\([^"]*\)".*/\1/p')
    if [ "$_vis" = "PUBLIC" ]; then
      _pass "remote repository is PUBLIC (${_url})"
    else
      _fail "remote repository visibility is '${_vis}', expected PUBLIC"
    fi

    for _pair in "LICENSE:LICENSE" \
                 "skills/in-your-own-words/SKILL.md:skills/in-your-own-words/SKILL.md" \
                 "skills/reframe/SKILL.md:skills/reframe/SKILL.md" \
                 "skills/sharpen/SKILL.md:skills/sharpen/SKILL.md"; do
      _rel=${_pair%%:*}
      _pushed="${TMP_RUN}/pushed_$(printf '%s' "$_rel" | tr '/' '_')"
      _upstream="${TMP_RUN}/ref_$(printf '%s' "$_rel" | tr '/' '_')"
      case "$_rel" in
        LICENSE) _up_path="pstack/LICENSE" ;;
        *) _up_path="pstack/${_rel}" ;;
      esac
      if ! _fetch "${RAW_REMOTE}/${_rel}" "$_pushed"; then
        _fail "remote ${_rel} could not be downloaded from ${RAW_REMOTE}"
        continue
      fi
      if ! _fetch "${RAW_UPSTREAM}/${_up_path}" "$_upstream"; then
        _fail "upstream reference for ${_rel} could not be downloaded"
        continue
      fi
      _pushed_hash=$(_sha "$_pushed")
      _upstream_hash=$(_sha "$_upstream")
      if [ -n "$_pushed_hash" ] && [ "$_pushed_hash" = "$_upstream_hash" ]; then
        _pass "remote ${_rel} sha256 matches upstream @${PINNED_SHA} (${_pushed_hash})"
      else
        _fail "remote ${_rel} sha256 mismatch (pushed=${_pushed_hash:-none} upstream=${_upstream_hash:-none})"
      fi
    done
  fi
fi

# ---------------------------------------------------------------- summary
printf '\n'
if [ "$FAILS" -eq 0 ]; then
  printf 'ALL CHECKS PASSED\n'
  exit 0
fi
printf 'CHECKS FAILED: %s\n' "$FAILS"
exit 1
