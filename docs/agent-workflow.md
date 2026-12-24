# Agent workflow

Codex App and CLI read the project rules from `AGENTS.md`.

## Clone and activate

Clone recursively, or initialize the pin after cloning:

```sh
git clone --recurse-submodules https://github.com/cleveralbatraoz/unseeing.git
cd unseeing
git submodule update --init --depth 1 -- tools/superpowers
```

Install the pinned plugin from the primary checkout.

```sh
tools/setup-agents.sh codex
```

The script validates the gitlink and upstream manifests, registers the pinned
checkout's `superpowers-dev` local marketplace, installs and enables
`superpowers@superpowers-dev`, and compares the installed skill tree with the
repository pin. It does not silently replace another Superpowers selector.
Follow its exact removal commands, or use `--migrate` to remove only competing
Superpowers selectors and stale `superpowers-dev` registrations while leaving
all unrelated plugins and marketplaces untouched.

Start a new Codex session after installation to load the plugin.

## Diagnose conflicts

Inspect host state without changing it:

```sh
codex plugin list --available --json
codex plugin marketplace list --json
ci/verify-superpowers.sh full
```

There must be one enabled `superpowers@superpowers-dev` at version 6.3.0 and
its marketplace root must be this checkout's `tools/superpowers`. If two
durable clones compete for the same host registration, choose the clone whose
pin should govern and run its setup with `--migrate`.

## Upgrade the pin

Never follow upstream `main`. On a clean isolated feature branch run:

```sh
tools/update-superpowers.sh vX.Y.Z
```

The updater fetches only that canonical tag, verifies its peeled commit and
manifest versions, checks out the candidate detached, and displays the commit
and diff summary. Review the supply-chain change before staging the
`tools/superpowers` gitlink. Run full verification and repository tests, merge
through the normal review workflow, then rerun `tools/setup-agents.sh` from the
durable primary checkout and restart the hosts.

## Build and deployment boundary

Superpowers is developer tooling only. `.gitmodules` and `tools/superpowers`
are `export-ignore`; game builds, ordinary local/production pipelines, and
deployment archives perform metadata checks but never fetch or execute it.
GitHub CI first checks parent metadata with checkout credentials disabled,
then initializes exactly `tools/superpowers` and runs full verification.
