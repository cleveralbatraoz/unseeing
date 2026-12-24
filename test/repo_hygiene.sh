#!/bin/sh
# Repository hygiene gate — the invariants that keep this a source-only repo.
#
# Pure POSIX sh, no network, no Godot — runs anywhere ci/pipeline.sh runs.
set -eu

# An inherited GIT_DIR overrides git -C and can make the archive self-check
# read the caller's index.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_QUARANTINE_PATH GIT_PREFIX \
  GIT_COMMON_DIR GIT_NAMESPACE

DIR="$(cd "$(dirname "$0")/.." && pwd)"
FAIL=0

ok() { echo "hygiene: OK   $1"; }
bad() { echo "hygiene: FAIL $1"; FAIL=1; }
skip() { echo "hygiene: SKIP $1"; }

# Half these checks interrogate the index, while a source archive extracted by
# a user has no Git metadata. Run there unguarded they do not merely fail —
# `git ls-files` fatals to an
# EMPTY list, and an empty list satisfies "no file is too large", so the
# invariant reports OK while checking nothing. A vacuous pass is worse than a
# failure, so ask once and skip loudly rather than let git answer from nothing.
HAVE_INDEX=0
if git -C "$DIR" rev-parse --git-dir >/dev/null 2>&1; then HAVE_INDEX=1; fi

# --- ignore rules -----------------------------------------------------------
# .claude/ holds per-session agent worktrees. Untracked AND unignored, a
# `git add -A` stages them as embedded-repo gitlinks with no .gitmodules:
# they clone as empty directories and `git submodule status` exits 128.
#
# game/override.cfg is the per-run project-setting override the rendered
# probe writes to boot windowed (the project defaults to full screen and the
# engine's --windowed flag cannot beat a project setting). It is deleted on
# the way out, but a killed run leaves it — and committed, it would silently
# un-fullscreen the shipped game.
#
# .superpowers/ is the scratch workspace the subagent-driven-development skill
# writes one directory per plan into: task briefs, implementer reports, review
# packages, and the progress ledger that survives compaction. The skill drops a
# self-ignoring `.gitignore` into `.superpowers/sdd/` — one level down, and only
# once its first script has run. So between entering a plan and that first call
# the ledger is untracked and unignored, exactly the window in which
# `git add -A` swallows it, and anything written outside `sdd/` is never
# covered at all. The standing rule belongs here, not in a directory the tool
# creates for itself.
#
# game/addons/godot_mcp/ is the godot-mcp editor addon: a developer tool, and
# the one tenant of game/addons/ that must never be committed. Tracking it would
# pollute every source clone and Git archive even though export presets exclude
# addons/*. On each push to `main`, `.github/workflows/test.yml` tests the Web
# export and uploads only `game/build/web` to GitHub Pages. Enabling exact 4.1.0
# is worktree-local temporary state:
# it writes a plugin row, autoload and four project settings, all of which the
# owning session must restore rather than treating addon deletion as uninstall.
if [ "$HAVE_INDEX" = 0 ]; then
  skip "ignore rules (no git metadata — exported source tree)"
else
  for p in .claude/settings.json .claude/worktrees/some-task/README.md \
           .worktrees/some-task/README.md \
           game/override.cfg .superpowers/sdd/a-plan/progress.md \
           game/addons/godot_mcp/plugin.cfg; do
    if git -C "$DIR" check-ignore -q "$p" 2>/dev/null; then
      ok "$p is ignored"
    else
      bad "$p is NOT ignored (no .gitignore rule covers it)"
    fi
  done
fi

# --- shared agent contract and the sole sanctioned gitlink -----------------
if [ "${HYGIENE_NESTED:-0}" = 1 ]; then
  skip "agent contract (nested self-check carries only test infrastructure)"
elif [ "$HAVE_INDEX" = 0 ]; then
  [ -s "$DIR/AGENTS.md" ] && ok "AGENTS.md is present in exported tree" || bad "AGENTS.md is missing or empty"
  [ ! -e "$DIR/.gitmodules" ] && [ ! -e "$DIR/tools/superpowers" ] \
    && ok "developer agent tooling is absent from exported tree" \
    || bad "developer agent tooling leaked into exported tree"
else
  if git -C "$DIR" ls-files --error-unmatch AGENTS.md >/dev/null 2>&1 \
     && [ -s "$DIR/AGENTS.md" ] && [ "$(wc -c < "$DIR/AGENTS.md" | tr -d ' ')" -le 24576 ]; then
    ok "AGENTS.md is tracked, nonempty, and at most 24 KiB"
  else
    bad "AGENTS.md must be tracked, nonempty, and at most 24 KiB"
  fi
  "$DIR/ci/verify-superpowers.sh" metadata >/dev/null 2>&1 \
    && ok "Superpowers metadata and gitlink are pinned" \
    || bad "Superpowers metadata or gitlink violates the pin"
fi

# --- developer-only MCP tooling stays out of source archives ----------------
# The client manifest and addon installer are useful in a developer checkout.
# Assert both halves of the `.gitattributes` contract: the tracked files remain
# available locally while export-ignore removes them from a source archive.
if [ "${HYGIENE_NESTED:-0}" = 1 ]; then
  skip "developer-only MCP archive boundary (nested scratch tree carries no MCP tooling)"
elif [ "$HAVE_INDEX" = 0 ]; then
  if [ ! -e "$DIR/.mcp.json" ] && [ ! -e "$DIR/tools/setup-mcp.sh" ]; then
    ok "developer-only MCP tooling is absent from exported tree"
  else
    bad "developer-only MCP tooling leaked into exported tree"
  fi
else
  if [ -s "$DIR/.mcp.json" ] && [ -x "$DIR/tools/setup-mcp.sh" ]; then
    ok "developer-only MCP tooling remains available in the checkout"
  else
    bad "developer checkout must retain .mcp.json and executable tools/setup-mcp.sh"
  fi

  if [ "$(sed -n '2p' "$DIR/tools/setup-mcp.sh")" = \
    '# Installs the godot-mcp editor addon, so any MCP-capable development client' ]; then
    ok "setup-mcp describes an MCP-capable client without vendor coupling"
  else
    bad "setup-mcp must describe an MCP-capable client without vendor coupling"
  fi

  # A worktree-local ignored addon and tracked project preimage make Enable a
  # per-worktree session step. "Once per machine" strands later worktrees with
  # neither addon nor a safe restoration boundary.
  if grep -Fqx \
    'echo "setup-mcp: addon installed — one manual Enable step per worktree session:"' \
    "$DIR/tools/setup-mcp.sh"; then
    ok "setup-mcp names the per-worktree session Enable boundary"
  else
    bad "setup-mcp must not describe Enable as a once-per-machine step"
  fi
  if grep -Fqx \
    'echo "setup-mcp:   Disable, close the editor, and verify only the autoload plus four settings remain"' \
    "$DIR/tools/setup-mcp.sh" \
    && grep -Fqx \
    'echo "setup-mcp:   then restore captured clean project.godot before commit"' \
    "$DIR/tools/setup-mcp.sh"; then
    ok "setup-mcp names the exact tracked-project restoration boundary"
  else
    bad "setup-mcp must require tracked project restoration after the session"
  fi

  MCP_PIN_TMP="$(mktemp -d)"
  mkdir "$MCP_PIN_TMP/bin"
  printf '%s\n' '#!/bin/sh' "printf '%s\\n' v20.19.2" > "$MCP_PIN_TMP/bin/node"
  printf '%s\n' '#!/bin/sh' \
    'printf '\''%s\n'\'' "$@" > "$UNSEEING_MCP_NPX_CAPTURE"' > "$MCP_PIN_TMP/bin/npx"
  chmod 700 "$MCP_PIN_TMP/bin/node" "$MCP_PIN_TMP/bin/npx"
  MCP_PIN_STATUS=0
  PATH="$MCP_PIN_TMP/bin:/usr/bin:/bin" \
    GODOT_MCP_VERSION=9.9.9 \
    UNSEEING_MCP_NPX_CAPTURE="$MCP_PIN_TMP/npx.args" \
    sh "$DIR/tools/setup-mcp.sh" > "$MCP_PIN_TMP/output" 2>&1 \
    || MCP_PIN_STATUS=$?
  if [ "$MCP_PIN_STATUS" -eq 2 ] \
    && grep -Fq 'GODOT_MCP_VERSION overrides are unsupported' "$MCP_PIN_TMP/output" \
    && [ ! -e "$MCP_PIN_TMP/npx.args" ] \
    && grep -Fq '"args": ["-y", "@satelliteoflove/godot-mcp@4.1.0"]' "$DIR/.mcp.json"; then
    ok "setup-mcp rejects version overrides before npx and stays lockstep-pinned at 4.1.0"
  else
    bad "setup-mcp must reject version overrides before npx and stay lockstep-pinned at 4.1.0"
  fi
  rm -rf "$MCP_PIN_TMP"

  # Read the candidate .gitattributes from the working tree so the fix can be
  # proved before commit; after commit this is the repository archive contract.
  MCP_ARCHIVE_PATHS="$(git -C "$DIR" archive --worktree-attributes HEAD | tar -tf - \
    | grep -E '^(\.mcp\.json|tools/setup-mcp\.sh)$' || true)"
  if [ -z "$MCP_ARCHIVE_PATHS" ]; then
    ok "developer-only MCP tooling is absent from git archive"
  else
    bad "developer-only MCP tooling leaked into git archive:"
    echo "$MCP_ARCHIVE_PATHS" | sed 's/^/hygiene:      /'
  fi
fi

# --- developer-agent tooling stays in a checkout, out of source archives ---
# The setup entry points and their own behavior test need the pinned submodule
# and host CLIs. A source archive keeps only the small context gate and the
# test that proves that boundary, without executing or depending on developer
# tooling. The Pages workflow publishes only `game/build/web` separately.
if [ "${HYGIENE_NESTED:-0}" = 1 ]; then
  skip "developer-agent archive boundary (nested scratch tree carries no agent tooling)"
elif [ "$HAVE_INDEX" = 0 ]; then
  if [ ! -e "$DIR/.gitmodules" ] \
    && [ ! -e "$DIR/tools/setup-agents.sh" ] \
    && [ ! -e "$DIR/tools/update-superpowers.sh" ] \
    && [ ! -e "$DIR/test/setup_agents_test.sh" ]; then
    ok "developer-agent tooling is absent from exported tree"
  else
    bad "developer-agent tooling leaked into exported tree"
  fi
  if [ -x "$DIR/ci/run_agent_tooling_self_test.sh" ] \
    && [ -x "$DIR/test/ci_agent_tooling_gate_test.sh" ]; then
    ok "the archive retains its developer-tool omission gate and regression"
  else
    bad "the archive lost its developer-tool omission gate or regression"
  fi
else
  if [ -x "$DIR/tools/setup-agents.sh" ] \
    && [ -x "$DIR/test/setup_agents_test.sh" ] \
    && [ -x "$DIR/ci/run_agent_tooling_self_test.sh" ] \
    && [ -x "$DIR/test/ci_agent_tooling_gate_test.sh" ]; then
    ok "developer checkout retains agent tooling and its archive gate"
  else
    bad "developer checkout lost agent tooling or its archive gate"
  fi

  # Test the archive of the staged tree, which matches HEAD in CI.
  AGENT_TREE="$(git -C "$DIR" write-tree)"
  AGENT_ARCHIVE="$(git -C "$DIR" archive --worktree-attributes "$AGENT_TREE" | tar -tf -)"
  AGENT_LEAKS="$(printf '%s\n' "$AGENT_ARCHIVE" \
    | grep -E '^(\.gitmodules|tools/(setup-agents|update-superpowers)\.sh|test/setup_agents_test\.sh)$' \
    || true)"
  if [ -z "$AGENT_LEAKS" ]; then
    ok "developer-agent tooling is absent from git archive"
  else
    bad "developer-agent tooling leaked into git archive:"
    printf '%s\n' "$AGENT_LEAKS" | sed 's/^/hygiene:      /'
  fi
  for required in ci/run_agent_tooling_self_test.sh test/ci_agent_tooling_gate_test.sh; do
    if printf '%s\n' "$AGENT_ARCHIVE" | grep -qx "$required"; then
      ok "git archive retains $required"
    else
      bad "git archive lost required source-archive gate $required"
    fi
  done
fi

# --- the one addon that must stay out --------------------------------------
# The ignore rule above is half the guard: it stops `git add -A` from sweeping
# the addon in. This is the other half, and it is the one that matters after
# the fact — `git add -f` and a rule deleted in a later edit both defeat the
# first check while leaving this one to catch the result.
#
# Checked as a TRACKED-PATH question rather than a working-tree one on purpose:
# the addon is expected to be present on a developer's disk and absent from
# every commit, so its existence proves nothing either way. Only the index does.
if [ "$HAVE_INDEX" = 0 ]; then
  skip "godot-mcp addon stays untracked (no git metadata)"
else
  mcp="$(git -C "$DIR" ls-files -- 'game/addons/godot_mcp' | head -20)"
  if [ -z "$mcp" ]; then
    ok "game/addons/godot_mcp/ is not tracked"
  else
    bad "godot-mcp addon is TRACKED — it would pollute the repository and source archives:"
    echo "$mcp" | sed 's/^/hygiene:      /'
  fi
fi

# --- canonicalize mirror -----------------------------------------------------
# game/tests/probe/determinism_probe.gd and restore_probe.gd each carry their
# own copy of `canonicalize`/`_canonicalize_sequence` — the JSON-safe walk
# that decomposes every Vector2/3/4 and Basis lane into bare floats before
# JSON.stringify, which is what makes the state hash both probes print
# comparable at all. A gdUnit suite proving them byte-identical would need a
# live Godot runtime; this is the cheap POSIX half of that guarantee, run on
# every pipeline invocation. Marked with `# canonicalize-mirror: BEGIN/END`
# comments in both files (deliberately around the CODE only, not the doc
# comments above it, which are allowed to say different things).
DET_PROBE="$DIR/game/tests/probe/determinism_probe.gd"
RES_PROBE="$DIR/game/tests/probe/restore_probe.gd"
canon_block() { # canon_block <file>
  sed -n '/# canonicalize-mirror: BEGIN/,/# canonicalize-mirror: END/p' "$1" | sed '1d;$d'
}
# The source-export self-check copies only this script into its scratch tree.
if [ "${HYGIENE_NESTED:-0}" = 1 ]; then
  skip "canonicalize mirror (nested self-check scratch tree carries no game/)"
elif [ ! -f "$DET_PROBE" ] || [ ! -f "$RES_PROBE" ]; then
  bad "canonicalize mirror: probe file(s) missing ($DET_PROBE, $RES_PROBE)"
else
  CANON_TMP="$(mktemp -d)"
  canon_block "$DET_PROBE" >"$CANON_TMP/det.txt"
  canon_block "$RES_PROBE" >"$CANON_TMP/res.txt"
  if [ ! -s "$CANON_TMP/det.txt" ] || [ ! -s "$CANON_TMP/res.txt" ]; then
    bad "canonicalize mirror: BEGIN/END markers not found in $DET_PROBE and/or $RES_PROBE"
  elif diff -q "$CANON_TMP/det.txt" "$CANON_TMP/res.txt" >/dev/null; then
    ok "canonicalize mirror: $DET_PROBE and $RES_PROBE agree"
  else
    bad "canonicalize mirror DIVERGED between $DET_PROBE and $RES_PROBE:"
    diff "$CANON_TMP/det.txt" "$CANON_TMP/res.txt" | sed 's/^/hygiene:      /'
  fi
  rm -rf "$CANON_TMP"
fi

# One cat-file for the whole index rather than one per file: --batch-check
# reads object names on stdin, so 600+ blobs cost a single process.
if [ "$HAVE_INDEX" = 0 ]; then
  skip "tracked-file size invariant (no git metadata)"
else
  big="$(git -C "$DIR" ls-files -s \
    | awk '$1 != "160000" { print $2 }' \
    | sort -u \
    | git -C "$DIR" cat-file --batch-check='%(objectname) %(objectsize)' \
    | awk '$2 > 5242880 { print $1 }')"
  if [ -z "$big" ]; then
    ok "no tracked file exceeds 5 MiB"
  else
    bad "tracked files exceed 5 MiB:"
    for sha in $big; do
      git -C "$DIR" ls-files -s | grep -F "$sha" | sed 's/^/hygiene:      /'
    done
  fi
fi

# --- the git-less source-export contract ------------------------------------
# This gate runs first in ci/pipeline.sh and is also retained in source
# archives. Prove that its index-dependent checks skip loudly when Git metadata
# is absent by rerunning it against a deliberately minimal extract.
# HYGIENE_NESTED stops the recursion at one level.
if [ "${HYGIENE_NESTED:-0}" = 1 ]; then
  :
elif [ "$HAVE_INDEX" = 0 ]; then
  skip "git-less source-export self-check (already running without an index)"
else
  # Copy the working tree version so this covers uncommitted changes too.
  X="$(mktemp -d)"
  mkdir -p "$X/test"
  cp -p "$DIR/test/repo_hygiene.sh" "$X/test/repo_hygiene.sh"

  # Exercise both a genuinely absent GIT_DIR and a poisoned inherited value;
  # either must lead to the same explicit git-less behavior.
  extract_probe() { # extract_probe <label> [GIT_DIR value]
    lbl="$1"
    egot=0
    # GIT_DIR must be genuinely ABSENT for the clean case, not set to "" —
    # an empty value is still an override, and git resolves it to the cwd,
    # so passing "" would quietly make both probes test the same poisoned
    # environment and the clean one would never be exercised at all.
    if [ "$#" -ge 2 ]; then
      (
        cd "$X" || exit 99
        GIT_DIR="$2" HYGIENE_NESTED=1 sh "$X/test/repo_hygiene.sh"
      ) >"$X/.out" 2>&1 || egot=$?
    else
      (
        cd "$X" || exit 99
        HYGIENE_NESTED=1 sh "$X/test/repo_hygiene.sh"
      ) >"$X/.out" 2>&1 || egot=$?
    fi
    if [ "$egot" -eq 0 ]; then
      ok "$lbl"
    else
      bad "$lbl — this breaks the git-less source-export contract:"
      sed 's/^/hygiene:      /' "$X/.out"
    fi
    # A vacuous pass is the failure mode that hides here, so demand the skips.
    if grep -q 'SKIP tracked-file size invariant' "$X/.out"; then
      ok "$lbl: index checks skip loudly rather than pass on an empty list"
    else
      bad "$lbl: index checks did not announce themselves as skipped"
      sed 's/^/hygiene:      /' "$X/.out"
    fi
  }

  extract_probe "survives a git-less source archive"
  extract_probe "survives an inherited GIT_DIR value" .
  rm -rf "$X"
fi

# AGENTS.md's source policy: "Commit Godot `.import` and `.uid` sidecars."
# Nothing enforced it. Godot mints a FRESH uid for a missing sidecar on every
# machine that opens the project, so an omission is a per-clone identity: the
# file shows as untracked churn on a clean checkout, and any `uid://`
# reference to it resolves differently per developer. Three files reached
# this branch without one.
MISSING_UID="$(
  git -C "$DIR" ls-files -- 'game/*.gd' 'game/*.gdshader' 'game/*.gdshaderinc' \
    | grep -v '^game/addons/' \
    | while IFS= read -r f; do
        git -C "$DIR" ls-files --error-unmatch "$f.uid" >/dev/null 2>&1 || printf '%s\n' "$f"
      done
)"
if [ -z "$MISSING_UID" ]; then
  ok "every tracked script and shader carries its .uid sidecar"
else
  bad "tracked files are missing their Godot .uid sidecar:"
  printf '%s\n' "$MISSING_UID" | sed 's/^/hygiene:      /'
  echo "hygiene:      run: godot --headless --path game --import, then commit them"
fi

exit "$FAIL"
