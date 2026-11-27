#!/usr/bin/env bash
#
# setup.sh: wire Claude Code (director / reviewer) to the Antigravity CLI `agy`
# (Gemini 4 Neon, heavy builder) through the community plugin
# yuting0624/antigravity-for-claude-code.
#
# Run it on YOUR machine (macOS, Linux or WSL), ideally from inside the project agy
# should build in:
#   ./setup.sh                                   # interactive
#   ./setup.sh --dry-run                         # show every change, write nothing
#   ./setup.sh --project ~/code/app --claude-md global --yes
#
# Steps: 1 audit OS + agy (version, sign-in, Gemini 4 Neon) · 2 install + configure the
# plugin · 3 narrow agy write permissions · 4 delegation contract in CLAUDE.md ·
# 5 read-only smoke test + cheat sheet.
#
# Idempotent: re-running updates its managed block and rules in place. Each file it
# edits is first copied to <file>.bak.<timestamp>.
#
# Exit codes: 0 done · 1 usage/error · 2 agy not installed · 3 agy not signed in ·
#             4 smoke test failed

set -uo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
MARKETPLACE_SRC="yuting0624/antigravity-for-claude-code"
MARKETPLACE_NAME="antigravity-for-claude-code"
PLUGIN_ID="antigravity@antigravity-for-claude-code"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
AGY_SETTINGS="$HOME/.gemini/antigravity-cli/settings.json"
USAGE_LOG="$HOME/.cache/antigravity-claude/usage.log"
AGY_INSTALL_CMD='curl -fsSL https://antigravity.google/cli/install.sh | bash'
AGY_DOCS='https://antigravity.google/docs/cli/install'
BEGIN_MARK='<!-- BEGIN claude-agy-contract (managed by setup.sh; re-run it to update) -->'
END_MARK='<!-- END claude-agy-contract -->'
STAMP="$(date +%Y%m%d-%H%M%S)"

PROJECTS=()
CLAUDE_MD_SCOPE=""
TEST_RULE=0 SKIP_PLUGIN=0 SKIP_SMOKE=0 ASSUME_YES=0 DRY_RUN=0 SPEC_ONLY=0 REPO_KIT=0
PLUGIN_READY=0 SMOKE_RC=0

# ---------------------------------------------------------------- helpers
if [ -t 1 ]; then B=$'\033[1m' G=$'\033[32m' Y=$'\033[33m' R=$'\033[31m' N=$'\033[0m'; else B="" G="" Y="" R="" N=""; fi
step() { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$N" "$*"; }
warn() { printf '  %s⚠%s %s\n' "$Y" "$N" "$*"; }
bad()  { printf '  %s✗%s %s\n' "$R" "$N" "$*"; }
info() { printf '    %s\n' "$*"; }
die()  { bad "$*"; exit 1; }

usage() {
  sed -n '3,22p' "$0" | sed 's/^# \{0,1\}//'
  cat <<'EOF'
Options:
  --project <dir>          project agy may write to (repeatable; default: current git repo)
  --claude-md <scope>      global | repo | skip   (default: ask; --yes picks global)
  --test-rule              also allow agy to run the project's test command unattended
  --skip-plugin            don't install/configure the Claude Code plugin
  --skip-smoke             don't run the read-only smoke test
  --spec-only              SPEC.md two-terminal workflow only (forced on native Windows)
  --repo-kit               only add the CLAUDE.md contract + .claude/agy-kit/ to the project(s);
                           no agy, plugin or permission changes (used by Director mode in the cloud)
  -y, --yes                accept defaults, no prompts
  -n, --dry-run            print what would change, write nothing
  -h, --help
EOF
  exit "${1:-0}"
}

# Prompts read the terminal, so they work even when stdout is piped.
ask() {   # ask <question> <default> -> prints the answer
  local q="$1" def="$2" a=""
  if [ "$ASSUME_YES" -eq 1 ] || [ ! -r /dev/tty ]; then printf '%s' "$def"; return; fi
  printf '  ? %s [%s] ' "$q" "$def" >/dev/tty
  IFS= read -r a </dev/tty || a=""
  printf '%s' "${a:-$def}"
}
yes_no() { case "$(ask "$1 (y/n)" "$2")" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac; }

TO_CMD=""
command -v timeout  >/dev/null 2>&1 && TO_CMD="timeout"
[ -z "$TO_CMD" ] && command -v gtimeout >/dev/null 2>&1 && TO_CMD="gtimeout"
# Run agy with a wall-clock cap. Output goes to a file, never a pipe: agy's MCP children
# can hold an inherited pipe open forever (plugin issue #37).
agy_capped() {  # agy_capped <secs> <outfile> <agy args...>
  local secs="$1" out="$2"; shift 2
  if [ -n "$TO_CMD" ]; then "$TO_CMD" --kill-after=5 "$secs" agy "$@" >"$out" 2>&1 </dev/null
  else agy "$@" >"$out" 2>&1 </dev/null; fi
}

# ~-abbreviate a path. (Not ${p/#$HOME/~}: bash 5.2 tilde-expands that replacement again.)
# shellcheck disable=SC2088  # the literal ~ is the point
tildify() { case "$1" in "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;; *) printf '%s' "$1" ;; esac; }

ver_lt() {  # ver_lt a b: true when version a < b (pure shell; `sort -V` isn't universal)
  local i x y
  for i in 1 2 3; do
    x="$(printf '%s' "$1" | cut -d. -f"$i")"; y="$(printf '%s' "$2" | cut -d. -f"$i")"
    case "$x" in ''|*[!0-9]*) x=0 ;; esac; case "$y" in ''|*[!0-9]*) y=0 ;; esac
    [ "$x" -lt "$y" ] && return 0; [ "$x" -gt "$y" ] && return 1
  done
  return 1
}

# install_contract <CLAUDE.md path> <kit dir> <kit dir as written in the contract>
# Kit files: SPEC.template.md, DIRECTION.template.md, visual-check.mjs. {{KIT}} is
# replaced with the kit path in the contract and the SPEC template.
install_contract() {
  local md="$1" kit="$2" kit_ref="$3"
  if [ "$DRY_RUN" -eq 1 ]; then
    info "would write the contract block into $md and the kit files into $kit"; return 0
  fi
  mkdir -p "$(dirname "$md")" "$kit"
  python3 - "$md" "$KIT_DIR/templates" "$kit" "$kit_ref" "$BEGIN_MARK" "$END_MARK" "$STAMP" <<'PY'
import os, re, shutil, sys
md, src, kit, kit_ref, begin, end, stamp = sys.argv[1:8]
def render(name):
    return open(os.path.join(src, name), encoding="utf-8").read().replace("{{KIT}}", kit_ref)
for name in ("SPEC.template.md", "DIRECTION.template.md", "visual-check.mjs"):
    with open(os.path.join(kit, name), "w", encoding="utf-8") as f:
        f.write(render(name))
body = render("claude-md-contract.md").strip()
block = "%s\n%s\n%s\n" % (begin, body, end)
old = open(md, encoding="utf-8").read() if os.path.exists(md) else ""
pat = re.compile(re.escape(begin) + r".*?" + re.escape(end) + r"\n?", re.S)
new = pat.sub(lambda m: block, old, count=1) if pat.search(old) else (old.rstrip() + "\n\n" + block if old.strip() else block)
if new == old:
    print("  \u2713 contract already up to date in " + md); sys.exit(0)
if old:
    shutil.copy2(md, md + ".bak." + stamp); print("    backup: " + md + ".bak." + stamp)
with open(md, "w", encoding="utf-8") as f:
    f.write(new)
print("  \u2713 contract written to " + md)
PY
  ok "kit files (SPEC + DIRECTION templates, visual-check.mjs): $(tildify "$kit")"
}

# ---------------------------------------------------------------- args
while [ $# -gt 0 ]; do
  case "$1" in
    --project)     [ $# -ge 2 ] || usage 1; PROJECTS+=("$2"); shift 2 ;;
    --claude-md)   [ $# -ge 2 ] || usage 1; CLAUDE_MD_SCOPE="$2"; shift 2 ;;
    --test-rule)   TEST_RULE=1; shift ;;
    --skip-plugin) SKIP_PLUGIN=1; shift ;;
    --skip-smoke)  SKIP_SMOKE=1; shift ;;
    --spec-only)   SPEC_ONLY=1; shift ;;
    --repo-kit)    REPO_KIT=1; shift ;;
    -y|--yes)      ASSUME_YES=1; shift ;;
    -n|--dry-run)  DRY_RUN=1; shift ;;
    -h|--help)     usage 0 ;;
    *)             bad "unknown option: $1"; usage 1 ;;
  esac
done
case "$CLAUDE_MD_SCOPE" in ""|global|repo|skip) ;; *) die "--claude-md must be global, repo or skip" ;; esac
[ "$DRY_RUN" -eq 1 ] && printf '%sDRY RUN: nothing will be written.%s\n' "$Y" "$N"
command -v python3 >/dev/null 2>&1 || die "python3 is required (the plugin needs it too). macOS: xcode-select --install"

# ================================================================ 1. audit
step "1/5 Audit: OS, shell, agy"

OS="$(uname -s 2>/dev/null || echo unknown)"
case "$OS" in
  Darwin) PLATFORM="macOS $(sw_vers -productVersion 2>/dev/null)" ;;
  Linux)  if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then PLATFORM="WSL"; else PLATFORM="Linux"; fi ;;
  MINGW*|MSYS*|CYGWIN*) PLATFORM="native Windows ($OS)" ;;
  *)      PLATFORM="$OS" ;;
esac
ok "platform: $PLATFORM · shell: $(basename "${SHELL:-unknown}") · running under bash ${BASH_VERSION%%(*}"
case "$PLATFORM" in
  native*)
    warn "headless 'agy -p' can hang with a 0-byte log here (no real ConPTY console; plugin issue #6)."
    info "Recommended: install WSL (wsl --install), keep repos under ~ inside WSL, and re-run this script there."
    info "Continuing in SPEC.md-only mode: no plugin, no headless calls. Run claude and agy in two terminals."
    SPEC_ONLY=1 ;;
esac
[ -z "$TO_CMD" ] && [ "$SPEC_ONLY" -eq 0 ] && warn "no timeout/gtimeout on PATH, so a hung agy call can't be capped (macOS: brew install coreutils)"

# --- projects
if [ "${#PROJECTS[@]}" -eq 0 ]; then
  top="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  [ -z "$top" ] && top="$(ask "Project directory agy may write to" "$PWD")"
  PROJECTS=("$top")
fi
RESOLVED=()
for p in "${PROJECTS[@]}"; do
  p="${p/#\~/$HOME}"
  [ -d "$p" ] || die "project directory not found: $p"
  p="$(cd "$p" && pwd -P)"
  case "$p" in "/"|"$HOME"|"$(cd "$HOME" 2>/dev/null && pwd -P)") die "refusing $p: too broad a write grant. Pass a project directory." ;; esac
  case "$PLATFORM:$p" in WSL:/mnt/*) warn "$p is on a Windows mount: agy reads it over 9p (20s+ per call). Move it under ~ in WSL." ;; esac
  git -C "$p" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || warn "$p is not a git repo: write delegations should run on a branch so you can review and revert"
  RESOLVED+=("$p")
done
PROJECTS=("${RESOLVED[@]}")
ok "project(s): ${PROJECTS[*]}"

if [ "$REPO_KIT" -eq 1 ]; then
  step "Repo kit: contract + .claude/agy-kit/ only"
  for p in "${PROJECTS[@]}"; do install_contract "$p/CLAUDE.md" "$p/.claude/agy-kit" ".claude/agy-kit"; done
  exit 0
fi

# --- agy
if ! command -v agy >/dev/null 2>&1; then
  if [ -x "$HOME/.local/bin/agy" ]; then
    bad "agy is installed at ~/.local/bin/agy but that directory isn't on PATH"
    info "fix: echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.$(basename "${SHELL:-bash}")rc, open a new shell, re-run."
  else
    bad "agy (Antigravity CLI) is not installed"
    info "One-time steps (docs: $AGY_DOCS):"
    info "  1. $AGY_INSTALL_CMD        # installs ~/.local/bin/agy"
    info "  2. agy --version                # open a new shell first if not found"
    info "  3. agy                          # sign in: choose '1. Google OAuth' with the personal"
    info "                                  # Google account that holds Google AI Pro, then /quit"
    info "     (over SSH / no browser: agy acp --login)"
    info "  4. agy models                   # 'Gemini 4 Neon' must be listed"
    info "Then re-run: $0"
  fi
  exit 2
fi
AGY_VER="$(agy --version 2>/dev/null </dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
ok "agy: $(command -v agy) (version ${AGY_VER:-unknown})"
if [ -n "$AGY_VER" ] && ver_lt "$AGY_VER" 1.5.7; then
  warn "agy $AGY_VER is older than 1.5.7: --mode accept-edits and parts of --read-only are missing. Run: agy update"
fi

if [ "$SPEC_ONLY" -eq 1 ]; then
  info "skipping 'agy models' (headless call) in SPEC-only mode; check it yourself in an interactive terminal"
else
  MODELS_F="$(mktemp "${TMPDIR:-/tmp}/agy-models.XXXXXX")"
  agy_capped 90 "$MODELS_F" models; rc=$?
  if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
    bad "'agy models' hung for 90s"
    info "Usually a sign-in prompt waiting for input. Run 'agy' interactively once, sign in, then re-run."
    rm -f "$MODELS_F"; exit 3
  fi
  if [ "$rc" -ne 0 ] || ! grep -qi 'gemini' "$MODELS_F"; then
    bad "agy can't list models (rc=$rc): not signed in, or the token expired"
    sed -n '1,5p' "$MODELS_F" | sed 's/^/      | /'
    info "fix: run 'agy', choose '1. Google OAuth', sign in with the Google AI Pro account, /quit, re-run."
    info "     over SSH: agy acp --login"
    rm -f "$MODELS_F"; exit 3
  fi
  ok "agy is signed in: $(grep -ci 'gemini' "$MODELS_F") Gemini models listed"
  NEON="$(grep -i 'gemini 4 neon' "$MODELS_F" | sed 's/^[[:space:]*-]*//' | paste -sd',' - | sed 's/,/, /g')"
  HYDRO="$(grep -i 'gemini 4 hydrogen' "$MODELS_F" | head -1 | sed 's/^[[:space:]*-]*//')"
  if [ -n "$NEON" ]; then
    ok "Gemini 4 Neon available: $NEON"
  else
    warn "Gemini 4 Neon is NOT in 'agy models'. Heavy builds would fall back to Carbon, then Argon, then 3.1 Pro."
    info "Likely causes: a Google Workspace account (consumer sign-in only gets starter models),"
    info "Google AI Pro not active on this account, or an old agy (agy update). To switch accounts: agy, /logout."
    yes_no "Continue anyway?" "y" || { rm -f "$MODELS_F"; exit 3; }
  fi
  [ -n "$HYDRO" ] && ok "Gemini 4 Hydrogen (flash tier) available: $HYDRO" \
                  || warn "Gemini 4 Hydrogen missing: the flash tier will fall back to Gemini 3.8 Flash"
  rm -f "$MODELS_F"
fi

# ================================================================ 2. plugin
step "2/5 Claude Code plugin: $PLUGIN_ID"
if [ "$SPEC_ONLY" -eq 1 ] || [ "$SKIP_PLUGIN" -eq 1 ]; then
  info "skipped"
elif ! command -v claude >/dev/null 2>&1; then
  warn "'claude' CLI not on PATH. Inside Claude Code run instead:"
  info "/plugin marketplace add $MARKETPLACE_SRC"
  info "/plugin install $PLUGIN_ID"
  info "/reload-plugins   (or restart Claude Code), then: /antigravity:setup"
else
  if [ "$DRY_RUN" -eq 1 ]; then
    info "would run: claude plugin marketplace add $MARKETPLACE_SRC  (or marketplace update)"
    info "would run: claude plugin install $PLUGIN_ID  (or plugin update)"
    info "would set options: default_tier=pro, usage_log=$USAGE_LOG"
  else
    if claude plugin marketplace list 2>/dev/null | grep -qF "$MARKETPLACE_NAME"; then
      claude plugin marketplace update "$MARKETPLACE_NAME" >/dev/null 2>&1 \
        && ok "marketplace refreshed" || warn "marketplace refresh failed (offline?); using the cached copy"
    else
      claude plugin marketplace add "$MARKETPLACE_SRC" >/dev/null 2>&1 \
        && ok "marketplace added" || warn "marketplace add failed; inside Claude Code: /plugin marketplace add $MARKETPLACE_SRC"
    fi
    if claude plugin list 2>/dev/null | grep -qF "$PLUGIN_ID"; then
      claude plugin update "$PLUGIN_ID" >/dev/null 2>&1; ok "plugin already installed (update checked)"
    elif claude plugin install "$PLUGIN_ID" >/dev/null 2>&1; then
      ok "plugin installed (user scope)"
    else
      warn "plugin install failed; inside Claude Code: /plugin install $PLUGIN_ID"
    fi
    # default_tier=pro: untiered delegations go to Gemini 4 Neon; pass --tier flash for bulk.
    # usage_log: keeps AGY_USAGE token counts even when stderr is trimmed from Claude's context.
    mkdir -p "$(dirname "$USAGE_LOG")"
    printf '{"default_tier":"pro","usage_log":"%s"}' "$USAGE_LOG" \
      | claude plugin configure "$PLUGIN_ID" --values-stdin >/dev/null 2>&1 \
      && ok "options set: default_tier=pro (Gemini 4 Neon), usage_log=$(tildify "$USAGE_LOG")" \
      || warn "couldn't set options; inside Claude Code: /plugin configure $PLUGIN_ID → default_tier = pro"
  fi
fi

# Only the plugin's read-only job/doctor commands run without a prompt in Claude Code.
# Launches (agy-delegate / agy-handoff / agy-job start) still ask once: agy-handoff runs
# agy with --dangerously-skip-permissions, so one click per whole feature stays a human gate.
CLAUDE_SETTINGS="$CLAUDE_DIR/settings.json"
if [ "$SPEC_ONLY" -eq 0 ] && [ "$SKIP_PLUGIN" -eq 0 ]; then
  python3 - "$CLAUDE_SETTINGS" "$DRY_RUN" "$STAMP" <<'PY' || warn "couldn't update $CLAUDE_SETTINGS (left unchanged)"
import json, os, shutil, sys
path, dry, stamp = sys.argv[1], sys.argv[2] == "1", sys.argv[3]
rules = ["Bash(agy-job status:*)", "Bash(agy-job result:*)", "Bash(agy-job list)", "Bash(agy-doctor)"]
data = {}
if os.path.exists(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
allow = data.setdefault("permissions", {}).setdefault("allow", [])
new = [r for r in rules if r not in allow]
print("  ✓ Claude Code allow rules: " + (", ".join(new) + (" (dry run)" if dry else " added") if new else "already present"))
if new and not dry:
    allow.extend(new)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path):
        shutil.copy2(path, path + ".bak." + stamp); print("    backup: " + path + ".bak." + stamp)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2); f.write("\n")
    os.replace(tmp, path)
PY
  PLUGIN_ROOT="$(ls -td "$CLAUDE_DIR"/plugins/cache/"$MARKETPLACE_NAME"/antigravity/*/ 2>/dev/null | head -1)"
  if [ -n "$PLUGIN_ROOT" ] && [ -x "${PLUGIN_ROOT}scripts/agy-delegate.sh" ]; then
    PLUGIN_READY=1
    ok "plugin scripts: $(tildify "$PLUGIN_ROOT")"
    [ "$DRY_RUN" -eq 0 ] && { bash "${PLUGIN_ROOT}scripts/doctor.sh" 2>&1 | grep -E '✗|⚠' | sed 's/^ */    doctor: /'; true; }
  fi
fi

# ================================================================ 3. agy permissions
step "3/5 agy write permissions ($(tildify "$AGY_SETTINGS"))"
RULES=()
for p in "${PROJECTS[@]}"; do RULES+=("write_file($p)"); done
if [ "$TEST_RULE" -eq 1 ]; then
  for p in "${PROJECTS[@]}"; do
    t=""
    if   [ -f "$p/package.json" ];   then t="npm test"
    elif [ -f "$p/pyproject.toml" ] || [ -f "$p/pytest.ini" ]; then t="pytest"
    elif [ -f "$p/go.mod" ];         then t="go test"
    elif [ -f "$p/Cargo.toml" ];     then t="cargo test"
    elif [ -f "$p/Makefile" ] && grep -q '^test:' "$p/Makefile"; then t="make test"
    fi
    if [ -n "$t" ]; then RULES+=("command($t)"); else warn "no test command detected in $p; no command() rule added"; fi
  done
fi
python3 - "$AGY_SETTINGS" "$DRY_RUN" "$STAMP" "${RULES[@]}" <<'PY' || warn "couldn't update agy settings (left unchanged)"
import json, os, re, shutil, sys
path, dry, stamp, rules = sys.argv[1], sys.argv[2] == "1", sys.argv[3], sys.argv[4:]
data = {}
if os.path.exists(path):
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except ValueError as e:
        print("  ✗ %s isn't plain JSON (%s); fix it by hand, nothing written" % (path, e)); sys.exit(1)
allow = data.setdefault("permissions", {}).setdefault("allow", [])
for r in allow:
    if isinstance(r, str) and re.search(r"<[^>]+>", r):
        print("  ⚠ existing rule %r still holds a <placeholder>: it grants nothing; replace or remove it" % r)
    if isinstance(r, str) and r.replace(" ", "") in ("command()", "write_file()"):
        print("  ⚠ existing rule %r has an empty body (matched EVERYTHING before agy 1.1.11); remove it" % r)
new = [r for r in rules if r not in allow]
for r in rules:
    print("  ✓ %s%s" % (r, "" if r in new else "  (already present)"))
if new and not dry:
    allow.extend(new)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path):
        shutil.copy2(path, path + ".bak." + stamp); print("    backup: " + path + ".bak." + stamp)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2); f.write("\n")
    os.replace(tmp, path)
print("    write_file(<dir>) matches recursively under <dir>; nothing outside it is granted.")
PY
info "Note: /antigravity:handoff and --yolo bypass these rules (--dangerously-skip-permissions):"
info "      run those on a feature branch or worktree only."

# ================================================================ 4. CLAUDE.md
step "4/5 Delegation contract in CLAUDE.md"
if [ -z "$CLAUDE_MD_SCOPE" ]; then
  info "global = ~/.claude/CLAUDE.md, every project on this machine (recommended)"
  info "repo   = <project>/CLAUDE.md, commit it so Claude Code on the web follows it too"
  CLAUDE_MD_SCOPE="$(ask "Where should the rules go? global / repo / skip" "global")"
fi
case "$CLAUDE_MD_SCOPE" in
  global|g) install_contract "$CLAUDE_DIR/CLAUDE.md" "$CLAUDE_DIR/agy-kit" "$(tildify "$CLAUDE_DIR")/agy-kit" ;;
  repo|r)   for p in "${PROJECTS[@]}"; do
              install_contract "$p/CLAUDE.md" "$p/.claude/agy-kit" ".claude/agy-kit"
            done
            info "commit CLAUDE.md and .claude/agy-kit/ so cloud sessions get them" ;;
  *)        info "skipped" ;;
esac
# Director mode: a small loader skill that points at this kit's playbook, so the playbook
# stays current with a `git pull` of the kit.
SKILL_DIR="$CLAUDE_DIR/skills/director-mode"
if [ "$DRY_RUN" -eq 1 ]; then
  info "would install the Director mode skill to $(tildify "$SKILL_DIR")"
else
  mkdir -p "$SKILL_DIR"
  python3 - "$KIT_DIR/templates/director-loader.md" "$SKILL_DIR/SKILL.md" "$KIT_DIR" <<'PY'
import sys
src, dst, kit = sys.argv[1:4]
with open(dst, "w", encoding="utf-8") as f:
    f.write(open(src, encoding="utf-8").read().replace("{{KIT_SRC}}", kit))
PY
  ok "Director mode skill: say \"Director mode: <what to build>\" or /director-mode"
fi

# visual-check.mjs needs Playwright in each web project.
if command -v node >/dev/null 2>&1; then
  for p in "${PROJECTS[@]}"; do
    [ -f "$p/package.json" ] || continue
    node -e 'require.resolve("playwright", { paths: [process.argv[1]] })' "$p" >/dev/null 2>&1 \
      || info "visual checks in $(tildify "$p"): npm i -D playwright && npx playwright install chromium"
  done
fi

# ================================================================ 5. smoke test
step "5/5 Read-only smoke test"
if [ "$SPEC_ONLY" -eq 1 ] || [ "$SKIP_SMOKE" -eq 1 ] || [ "$DRY_RUN" -eq 1 ]; then
  info "skipped"
elif [ "$PLUGIN_READY" -eq 0 ]; then
  warn "plugin scripts not found; after installing the plugin, run inside Claude Code:"
  info '/antigravity:delegate --tier pro --read-only --digest List the top-level entries of this repo and name the model you are running as. Change nothing.'
else
  P="${PROJECTS[0]}"
  before="$(git -C "$P" status --porcelain 2>/dev/null | cksum)"
  OUT="$(mktemp "${TMPDIR:-/tmp}/agy-smoke-out.XXXXXX")"; ERR="$(mktemp "${TMPDIR:-/tmp}/agy-smoke-err.XXXXXX")"
  info "delegating to agy (tier pro, --read-only --digest) in $P; usually 20–90 s"
  "${PLUGIN_ROOT}scripts/agy-delegate.sh" --tier pro --read-only --digest --timeout 5m --dir "$P" \
    "Read-only smoke test. Without modifying anything and without running shell commands, list the workspace's top-level entries, then state the exact model name you are running as. Answer in at most 5 bullets." \
    >"$OUT" 2>"$ERR" </dev/null
  SMOKE_RC=$?
  after="$(git -C "$P" status --porcelain 2>/dev/null | cksum)"
  MODEL_RAN="$(python3 - "$ERR" <<'PY'
import json, sys
m = ""
for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
    if line.startswith("AGY_USAGE "):
        try: m = json.loads(line[10:]).get("model", "") or m
        except ValueError: pass
print(m)
PY
)"
  if [ "$SMOKE_RC" -eq 0 ] && [ -s "$OUT" ]; then
    ok "delegation returned a digest ($(wc -c <"$OUT" | tr -d ' ') bytes):"
    sed -n '1,8p' "$OUT" | sed 's/^/      | /'
  else
    bad "delegation failed (exit $SMOKE_RC). Codes: 10 quota · 11 auth · 12 timeout · 14 model unavailable · 15 permission denied"
    grep -E 'AGY_SIGNAL|agy-delegate:' "$ERR" | head -5 | sed 's/^/      | /'
  fi
  case "$MODEL_RAN" in
    *[Nn]eon*) ok "routing: tier pro ran on $MODEL_RAN" ;;
    "")        warn "no AGY_USAGE line, so the model that ran is unknown (needs agy >= 1.1.8 and python3)" ;;
    *)         warn "routing: tier pro fell back to $MODEL_RAN (Gemini 4 Neon not usable on this sign-in)" ;;
  esac
  if [ "$before" = "$after" ]; then ok "permissions: workspace untouched (git status unchanged)"
  else bad "git status changed during a read-only run. Inspect: git -C \"$P\" status"; SMOKE_RC=4; fi
  [ -f "$USAGE_LOG" ] && ok "usage log: $(tildify "$USAGE_LOG")"
  rm -f "$OUT" "$ERR"
fi

# ================================================================ cheat sheet
if [ "$SPEC_ONLY" -eq 1 ]; then
  step "Cheat sheet (SPEC.md two-terminal mode)"
  cat <<'EOF'
  1. Terminal 1, claude:  "Spec <feature> as SPEC.md on branch feat/<slug>, commit it, then stop."
  2. Terminal 2:          git switch feat/<slug> && agy
                          ->  "Implement SPEC.md exactly and finish with its Handoff report."
  3. Terminal 1, claude:  "agy is done: review SPEC.md's Handoff report and git diff main...HEAD, run the gate."
  4. Fix-ups:             Claude appends a "## Round 2" list to SPEC.md, and you repeat step 2.
  When you move to WSL/macOS/Linux, re-run ./setup.sh there to get the plugin and headless delegation.
EOF
  exit 0
fi
step "Cheat sheet (inside Claude Code)"
cat <<'EOF'
  0. Once per project: "Write DIRECTION.md for this project" (Claude's taste, written down once).
  1. Build a feature on Neon (Claude reads nothing; tests or the visual check are the gate):
       git switch -c feat/x   then   /antigravity:handoff --tier pro --background <requirement>
       visual work: add --verify "node <kit>/visual-check.mjs --serve 'npm run dev' --url <url>"
  2. Batched implementation / bulk edits (Neon for real work, flash for routine):
       /antigravity:delegate --tier pro --mode accept-edits <whole batch>
       /antigravity:delegate --tier flash --read-only --digest <question about the repo>
  3. Long runs:   /antigravity:status   ·   /antigravity:result <id>   ·   /antigravity:cancel <id>
  4. Review what agy did:   git diff --stat   then   /antigravity:review  (cross-model second opinion)
     Judge the look: Claude views <= 3 images in shots/; for video: /antigravity:media <file> "<what to check>"
  5. Two-terminal / cloud fallback: ask Claude for a SPEC.md on a branch, then in terminal 2:
       agy   →   "Implement SPEC.md exactly and finish with its Handoff report."
  Health check any time: /antigravity:setup
EOF
[ "$SMOKE_RC" -ne 0 ] && exit 4
[ "$DRY_RUN" -eq 0 ] && [ "$SPEC_ONLY" -eq 0 ] && [ "$SKIP_PLUGIN" -eq 0 ] && printf '\nRestart Claude Code (or /reload-plugins) to load the plugin and options.\n'
exit 0
