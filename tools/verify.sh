#!/usr/bin/env bash
#
# tools/verify.sh - acceptance gate for this repository.
#
# Usage: bash tools/verify.sh [--log FILE] [--remote] [--proxy URL]
#
#   --log FILE  write the entire run to FILE (relative paths resolve against
#               the repo root); without it, output goes to stdout as before.
#   --remote    local checks + post-push remote checks.
#   --proxy URL  export https_proxy/http_proxy for this run only (not stored,
#               not printed).
#
# `gh` must be installed and authenticated for both modes; the script exits 1
# immediately with "FAIL gh is required" otherwise.
#
# Each run gets its own temp dir, so concurrent runs never share scratch files
# and their logs never interleave as long as each run passes its own --log.
#
# Bash 3.2 compatible. Uses only macOS built-ins plus curl, shasum, awk, sed,
# grep, and gh. No jq, no installs.
#
# Verification requires an authenticated `gh`: upstream and remote raw files are
# fetched with `gh api --cache 0` (no curl fallback - the fallback was unverified
# and stalled without gh, so it was removed). curl is used only to check README
# link HTTP status codes. No cached copies of the deliverables are used.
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
LOG_FILE=""
PROXY_URL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --remote) REMOTE_MODE=1 ;;
    --proxy)
      if [ $# -lt 2 ] || [ -z "$2" ]; then
        printf 'FAIL --proxy requires a URL\n' >&2
        exit 2
      fi
      PROXY_URL=$2
      shift
      ;;
    --proxy=*)
      PROXY_URL=${1#--proxy=}
      if [ -z "$PROXY_URL" ]; then
        printf 'FAIL --proxy requires a URL\n' >&2
        exit 2
      fi
      ;;
    --log)
      if [ $# -lt 2 ] || [ -z "$2" ]; then
        printf 'FAIL --log requires a file argument\n' >&2
        exit 2
      fi
      LOG_FILE=$2
      shift
      ;;
    --log=*)
      LOG_FILE=${1#--log=}
      if [ -z "$LOG_FILE" ]; then
        printf 'FAIL --log requires a file argument\n' >&2
        exit 2
      fi
      ;;
    -h|--help) sed -n '2,31p' "$0"; exit 0 ;;
    *) printf 'unknown option: %s\n' "$1" >&2; exit 2 ;;
  esac
  shift
done

# Optional HTTP proxy for this run only, taken from the command line so it is
# never read from the repository and never written to it. The value is only
# exported to child processes; it is never printed.
if [ -n "$PROXY_URL" ]; then
  export https_proxy="$PROXY_URL" http_proxy="$PROXY_URL" \
         HTTPS_PROXY="$PROXY_URL" HTTP_PROXY="$PROXY_URL"
fi

# Verification requires gh for upstream/remote fetches. Check before creating a
# temp dir or writing a log so a missing gh fails immediately and clearly.
if ! command -v gh >/dev/null 2>&1; then
  printf 'FAIL gh is required\n' >&2
  exit 1
fi

FAILS=0
_pass() { printf 'PASS %s\n' "$1"; }
_fail() { printf 'FAIL %s\n' "$1"; FAILS=$((FAILS + 1)); }

TMP_RUN=$(mktemp -d "${TMPDIR:-/tmp}/requirement-polish-verify.XXXXXX") \
  || { printf 'FAIL cannot create temp dir\n' >&2; exit 1; }
_cleanup() { rm -rf "$TMP_RUN"; }
trap _cleanup EXIT HUP INT TERM

# Optional caller-specified log. Relative FILE resolves against the repo root;
# the parent directory is created only when missing. All output from here on
# (including child command output) goes to exactly that file.
if [ -n "$LOG_FILE" ]; then
  case "$LOG_FILE" in
    /*) ;;
    *) LOG_FILE="${REPO_ROOT}/${LOG_FILE}" ;;
  esac
  _log_dir=$(dirname "$LOG_FILE")
  if [ ! -d "$_log_dir" ]; then
    mkdir -p "$_log_dir" 2>/dev/null \
      || { printf 'FAIL cannot create log directory %s\n' "$_log_dir" >&2; exit 1; }
  fi
  if ! ( : >> "$LOG_FILE" ) 2>/dev/null; then
    printf 'FAIL cannot write log file %s\n' "$LOG_FILE" >&2
    exit 1
  fi
  exec > "$LOG_FILE" 2>&1
fi

printf 'run: pid=%s temp=%s\n' "$$" "$TMP_RUN"

# ---------------------------------------------------------------- fetching
# Raw files are fetched only through gh api --cache 0: authenticated, explicitly
# no local HTTP cache, and a single code path. A gh failure is a real FAIL.
_fetch() { # url dest
  case "$1" in
    https://raw.githubusercontent.com/*) ;;
    *) return 1 ;;
  esac
  _raw_rest=${1#https://raw.githubusercontent.com/}
  _raw_owner=${_raw_rest%%/*}
  _raw_rest=${_raw_rest#*/}
  _raw_repo=${_raw_rest%%/*}
  _raw_rest=${_raw_rest#*/}
  _raw_ref=${_raw_rest%%/*}
  _raw_path=${_raw_rest#*/}
  if gh api "repos/${_raw_owner}/${_raw_repo}/contents/${_raw_path}?ref=${_raw_ref}" \
       --cache 0 -H "Accept: application/vnd.github.raw" > "$2" 2>/dev/null; then
    if [ -s "$2" ]; then return 0; fi
  fi
  return 1
}

# Retry loop for README link checks only, kept in shell rather than via curl's
# --retry flags so it also works with older curl builds; a transient network
# error must not become a false FAIL, and a persistent one must still FAIL.
_TRY_MAX=4

_http_code() { # url -> prints the last observed HTTP status code
  _attempt=1
  _code_seen="000"
  while [ "$_attempt" -le "$_TRY_MAX" ]; do
    _code_seen=$(curl -L -s -o /dev/null -w '%{http_code}' --connect-timeout 15 --max-time 30 -A "$UA" "$1" 2>/dev/null)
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
# Frontmatter, names, descriptions; then uniqueness across all eight skills.
: > "$TMP_RUN/names.tsv"

_record_name() { # name file
  if [ -n "$1" ]; then
    printf '%s\t%s\n' "$1" "$2" >> "$TMP_RUN/names.tsv"
  fi
}

for _s in in-your-own-words reframe sharpen requirement-polish; do
  _en="skills/${_s}/SKILL.md"
  if [ ! -f "$_en" ] && [ "$_s" = "requirement-polish" ]; then
    _fail "missing ${_en}"
  fi
  if [ -f "$_en" ]; then
    if [ "$_s" = "requirement-polish" ]; then
      if [ "$(sed -n '1p' "$_en")" = "---" ]; then
        _pass "${_en} starts with YAML frontmatter"
      else
        _fail "${_en} does not start with YAML frontmatter delimiter"
      fi
    fi
    _en_name=$(_fm_value "$_en" name)
    if [ "$_en_name" = "$_s" ]; then
      _pass "frontmatter name is '${_s}' in ${_en}"
    else
      _fail "frontmatter name in ${_en} is '${_en_name}', expected '${_s}'"
    fi
    _en_desc=$(_fm_value "$_en" description)
    if [ -n "$_en_desc" ]; then
      _pass "${_en} has a non-empty description"
    else
      _fail "${_en} has an empty description"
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
if [ "$_name_total" = "8" ]; then
  _pass "all eight skill names are distinct (${_name_total} unique)"
else
  _fail "expected 8 distinct skill names, found ${_name_total}"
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

  if grep -q '^## 从这里开始' "README.md"; then
    _pass "README.md contains the '## 从这里开始' section"
  else
    _fail "README.md is missing the '## 从这里开始' section"
  fi
  for _link_path in "requirement-polish/SKILL.md" "requirement-polish-zh/SKILL.md"; do
    if grep -qF "$_link_path" "README.md"; then
      _pass "README.md points to ${_link_path}"
    else
      _fail "README.md does not point to ${_link_path}"
    fi
  done
fi

# ---------------------------------------------------------------- check 7
# Reference integrity for the two new workflow skills. Tokens naming the three
# adapted skills must carry the language variant that matches the file:
# English cites the bare names only, Chinese cites only the -zh names. The
# requirement-polish names themselves are outside this check.
_check_skill_refs() { # file en|zh
  _rf=$1
  _rmode=$2
  if [ ! -f "$_rf" ]; then
    _fail "reference check: missing ${_rf}"
    return
  fi
  _rtokens=$(grep -oE '(in-your-own-words|reframe|sharpen)(-[a-z]+)?' "$_rf" | sort -u)
  _rbad=""
  for _rt in $_rtokens; do
    case "${_rmode}:${_rt}" in
      en:in-your-own-words|en:reframe|en:sharpen) ;;
      zh:in-your-own-words-zh|zh:reframe-zh|zh:sharpen-zh) ;;
      *) _rbad="${_rbad} ${_rt}" ;;
    esac
  done
  if [ -n "$_rbad" ]; then
    _fail "${_rf} references unexpected skill names:${_rbad}"
  else
    _pass "${_rf} only references allowed skill names"
  fi
  if [ "$_rmode" = "en" ]; then
    _rwants="in-your-own-words reframe sharpen"
  else
    _rwants="in-your-own-words-zh reframe-zh sharpen-zh"
  fi
  for _rw in $_rwants; do
    if printf '%s\n' "$_rtokens" | grep -qx "$_rw"; then
      _pass "${_rf} references ${_rw}"
    else
      _fail "${_rf} does not reference ${_rw}"
    fi
  done
}

_check_skill_refs "skills/requirement-polish/SKILL.md" "en"
_check_skill_refs "skills/requirement-polish-zh/SKILL.md" "zh"

# ---------------------------------------------------------------- check 8
# Fixed template content in the two new workflow skills: provenance, license,
# the eleven required headings and the pre-delivery checklist.
_check_template() { # file headings checklist phrase
  _tf=$1
  _theads=$2
  _tcheck=$3
  _tphrase=$4
  if [ ! -f "$_tf" ]; then
    _fail "template check: missing ${_tf}"
    return
  fi
  if grep -qF 'https://github.com/cursor/plugins/tree/main/pstack' "$_tf"; then
    _pass "${_tf} cites the upstream pstack tree URL"
  else
    _fail "${_tf} does not cite https://github.com/cursor/plugins/tree/main/pstack"
  fi
  if grep -qF 'MIT' "$_tf"; then
    _pass "${_tf} mentions the MIT license"
  else
    _fail "${_tf} does not mention MIT"
  fi
  if grep -qF "$_tphrase" "$_tf"; then
    _pass "${_tf} contains '${_tphrase}'"
  else
    printf 'INFO %s does not contain the optional phrase %s\n' "$_tf" "$_tphrase"
  fi
  _tmissing=""
  while IFS= read -r _th; do
    [ -n "$_th" ] || continue
    if ! grep -qxF "$_th" "$_tf"; then
      _tmissing="${_tmissing}${_th}; "
    fi
  done <<EOF
$_theads
EOF
  if [ -z "$_tmissing" ]; then
    _pass "${_tf} contains all 11 required template headings"
  else
    _fail "${_tf} missing template headings: ${_tmissing}"
  fi
  if grep -qxF "$_tcheck" "$_tf"; then
    _pass "${_tf} contains the checklist heading '${_tcheck}'"
  else
    _fail "${_tf} is missing the checklist heading '${_tcheck}'"
  fi
}

_EN_HEADINGS='## Task
## Why
## Background and known facts
## Professional approach
## Start from these source materials
## Methods and tools
## Choices to settle with a small experiment
## Actions that must stop and ask me
## Scope and no-go zones
## How to prove it is right
## How to report back'

_ZH_HEADINGS='## 任务
## 为什么做
## 背景与已知事实
## 专业做法
## 请从这些原始材料开始
## 方法与工具
## 先做小实验再决定的选择
## 执行中必须停下来问我的动作
## 范围与禁区
## 怎么证明做对了
## 汇报方式'

_check_template "skills/requirement-polish/SKILL.md" "$_EN_HEADINGS" \
  "## Pre-delivery checklist" "Fixed output template"
_check_template "skills/requirement-polish-zh/SKILL.md" "$_ZH_HEADINGS" \
  "## 交付前核对表" "固定输出模板"

# ---------------------------------------------------------------- check 9
# Personal-data scan over skills/. Only matching file paths are printed; the
# identity values themselves are never echoed. Attribution names (poteto,
# Lauren Tan) are provenance, not personal data, and are not scanned.
_PD_PATH_RE='(/Users/|/home/[^/[:space:]]+/|C:\\Users\\)'
_pd_path_hits=$(grep -RIlE "$_PD_PATH_RE" skills 2>/dev/null)
if [ -z "$_pd_path_hits" ]; then
  _pass "skills/ contains no absolute home paths"
else
  _fail "skills/ contains absolute home paths:"
  printf '%s\n' "$_pd_path_hits" | sed -e 's/^/      /'
fi

: > "$TMP_RUN/pd_terms"
_pd_git_name=$(git config --get user.name 2>/dev/null || true)
_pd_git_email=$(git config --get user.email 2>/dev/null || true)
_pd_home_base=$(basename "$HOME" 2>/dev/null || true)
_pd_gh_login=$(gh api user --jq .login 2>/dev/null || true)
for _pd_term in "$_pd_git_name" "$_pd_git_email" "$_pd_home_base" "$_pd_gh_login"; do
  if [ -n "$_pd_term" ]; then
    printf '%s\n' "$_pd_term" >> "$TMP_RUN/pd_terms"
  fi
done
if [ -s "$TMP_RUN/pd_terms" ]; then
  _pd_ident_hits=$(grep -RIlF -f "$TMP_RUN/pd_terms" skills 2>/dev/null)
else
  _pd_ident_hits=""
fi
if [ -z "$_pd_ident_hits" ]; then
  _pass "skills/ contains no git identity, home directory name, or gh login"
else
  _fail "skills/ contains local identity data:"
  printf '%s\n' "$_pd_ident_hits" | sed -e 's/^/      /'
fi

_PD_EMAIL_RE='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
_pd_email_hits=$(grep -RIlE "$_PD_EMAIL_RE" skills 2>/dev/null)
if [ -z "$_pd_email_hits" ]; then
  _pass "skills/ contains no email-like strings"
else
  _fail "skills/ contains email-like strings:"
  printf '%s\n' "$_pd_email_hits" | sed -e 's/^/      /'
fi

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

# ---------------------------------------------------------------- check 10
# The ColaSkill bundle. skills/requirement-polish-zh/ is the folder that gets
# packed and uploaded, so it has to be self-contained: SKILL.md, LICENSE, and
# a references/ copy of the three Chinese sub-skills that SKILL.md points at.
# Each reference is byte-identical to its standalone skill, so every file has
# exactly one source in this repository.
_ZH_BUNDLE="skills/requirement-polish-zh"

for _bf in "${_ZH_BUNDLE}/SKILL.md" "${_ZH_BUNDLE}/LICENSE"; do
  if [ -f "$_bf" ]; then
    _pass "bundle file ${_bf} exists"
  else
    _fail "bundle file ${_bf} is missing"
  fi
done

if [ -f "${_ZH_BUNDLE}/SKILL.md" ]; then
  _brefs=$(grep -oE 'references/[A-Za-z0-9._-]+\.md' "${_ZH_BUNDLE}/SKILL.md" | sort -u)
  _bref_count=$(printf '%s\n' "$_brefs" | awk 'NF' | wc -l | tr -d ' ')
  _bmissing=""
  for _br in $_brefs; do
    if [ ! -f "${_ZH_BUNDLE}/${_br}" ]; then
      _bmissing="${_bmissing} ${_br}"
    fi
  done
  if [ "$_bref_count" -eq 0 ]; then
    _fail "${_ZH_BUNDLE}/SKILL.md references no references/*.md files"
  elif [ -n "$_bmissing" ]; then
    _fail "${_ZH_BUNDLE}/SKILL.md points at files missing from the bundle:${_bmissing}"
  else
    _pass "${_ZH_BUNDLE}/SKILL.md references ${_bref_count} packaged files, all present"
  fi
else
  _fail "cannot extract references from ${_ZH_BUNDLE}/SKILL.md (file missing)"
fi

for _bs in in-your-own-words-zh reframe-zh sharpen-zh; do
  _bpack="${_ZH_BUNDLE}/references/${_bs}.md"
  _bsrc="skills/${_bs}/SKILL.md"
  if [ ! -f "$_bpack" ]; then
    _fail "bundle reference ${_bpack} is missing (copy of ${_bsrc})"
    continue
  fi
  if [ ! -f "$_bsrc" ]; then
    _fail "standalone source ${_bsrc} is missing"
    continue
  fi
  _bh_pack=$(_sha "$_bpack")
  _bh_src=$(_sha "$_bsrc")
  if [ -n "$_bh_pack" ] && [ "$_bh_pack" = "$_bh_src" ]; then
    _pass "${_bpack} sha256 matches ${_bsrc} (${_bh_pack})"
  else
    _fail "${_bpack} sha256 mismatch (bundle=${_bh_pack:-none} source=${_bh_src:-none})"
  fi
done

if [ -f "${_ZH_BUNDLE}/LICENSE" ] && [ -f "LICENSE" ]; then
  _bh_lic_bundle=$(_sha "${_ZH_BUNDLE}/LICENSE")
  _bh_lic_root=$(_sha "LICENSE")
  if [ -n "$_bh_lic_bundle" ] && [ "$_bh_lic_bundle" = "$_bh_lic_root" ]; then
    _pass "${_ZH_BUNDLE}/LICENSE sha256 matches LICENSE (${_bh_lic_bundle})"
  else
    _fail "${_ZH_BUNDLE}/LICENSE sha256 mismatch (bundle=${_bh_lic_bundle:-none} root=${_bh_lic_root:-none})"
  fi
else
  _fail "cannot compare ${_ZH_BUNDLE}/LICENSE with LICENSE (one is missing)"
fi

if [ -f "README.md" ]; then
  _bnote_missing=""
  for _bnote in "ColaSkill" "这一条就够"; do
    if ! grep -qF "$_bnote" "README.md"; then
      _bnote_missing="${_bnote_missing} ${_bnote}"
    fi
  done
  if [ -z "$_bnote_missing" ]; then
    _pass "README.md states that the single ColaSkill entry installs everything"
  else
    _fail "README.md is missing the single-install wording:${_bnote_missing}"
  fi
else
  _fail "cannot check the single-install wording: README.md is missing"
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

    # Files with no upstream counterpart (README, the workflow skills, and the
    # ColaSkill bundle contents) must be byte-identical to their local copies.
    for _rel in "README.md" \
                "skills/requirement-polish/SKILL.md" \
                "skills/requirement-polish-zh/SKILL.md" \
                "skills/requirement-polish-zh/LICENSE" \
                "skills/requirement-polish-zh/references/in-your-own-words-zh.md" \
                "skills/requirement-polish-zh/references/reframe-zh.md" \
                "skills/requirement-polish-zh/references/sharpen-zh.md"; do
      _remote_file="${TMP_RUN}/localref_$(printf '%s' "$_rel" | tr '/' '_')"
      if [ ! -f "$_rel" ]; then
        _fail "local ${_rel} missing for remote comparison"
        continue
      fi
      if ! _fetch "${RAW_REMOTE}/${_rel}" "$_remote_file"; then
        _fail "remote ${_rel} could not be downloaded from ${RAW_REMOTE}"
        continue
      fi
      _local_hash=$(_sha "$_rel")
      _remote_hash=$(_sha "$_remote_file")
      if [ -n "$_local_hash" ] && [ "$_local_hash" = "$_remote_hash" ]; then
        _pass "remote ${_rel} sha256 matches local (${_local_hash})"
      else
        _fail "remote ${_rel} sha256 mismatch (local=${_local_hash:-none} remote=${_remote_hash:-none})"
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
