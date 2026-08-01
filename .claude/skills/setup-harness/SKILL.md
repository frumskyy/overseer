---
name: setup-harness
description: Interactive post-install wiring for agent-harness-kit. Run once, immediately after scripts/install.sh has dropped hooks/agents/skills into this repo, to turn the raw files into a working setup — detects or scaffolds the stack, populates harness.config.toml against real commands, vendors the mattpocock planning skills, and offers to merge the Docker additions. Trigger whenever the user says "set up the harness", "finish installing the harness", or right after running install.sh.
---

# Setup Harness

`scripts/install.sh` is a dumb file-copier — it drops static templates into this repo and stops. This skill does the part that needs judgment: reading (or creating) the actual project so `harness.config.toml` reflects real commands instead of a guess, and finishing the vendoring steps a shell script can't do on its own.

## Process

1. **Determine the stack.** This kit ships opinionated presets for exactly two combos, both pairing a backend with a React frontend: **Python/FastAPI** and **.NET Clean Architecture**. Look for `pyproject.toml` or `*.csproj` at the repo root to detect which; confirm with the user rather than assuming. If neither exists (greenfield), ask which was decided during PRD/grilling. For anything outside these two, fall back to `harness.config.blank.toml` and ask the user directly what commands/scaffold apply — this skill doesn't try to guess for stacks it has no preset for.

2. **Scaffold if greenfield.** If no backend manifest exists yet, offer to generate a layered skeleton matching the Domain → Application → Infrastructure → API folder structure `trd-writer` already assumes for every ticket's steps — a generic starter template isn't enough, since the TRD's `layer` field has nothing to map onto if those folders don't exist:
   - **Python/FastAPI**: `domain/`, `application/`, `infrastructure/`, `api/` packages under `app/`, a minimal FastAPI app wired through those layers, `uv init` (or `poetry init`) for the manifest, one trivial passing test.
   - **.NET Clean Architecture**: the standard four-project layout (`Domain`, `Application`, `Infrastructure`, `Api`/`WebApi`) via `dotnet new sln` plus one `dotnet new classlib`/`webapi` per project, wired together, one trivial passing test.
   - **Frontend, either stack**: `npm create vite@latest frontend -- --template react-ts` (or equivalent) — both backends pair with a React frontend, and `e2e_test` already assumes a `frontend/` directory exists.
   Wait for confirmation before running any of this — it's the one step in this skill that writes outside `harness.config.toml`/`.claude/`, so don't assume approval.

3. **Populate `harness.config.toml`.** Start from `templates/config/harness.config.python-fastapi.toml` or `templates/config/harness.config.dotnet-clean-arch.toml` (or `.blank.toml` for anything else) and confirm each command actually runs in this repo (a dry run — e.g. `pytest --collect-only`, `dotnet test --list-tests` — not a full suite). Adjust any command that doesn't match the project's real tooling (e.g. `poetry run pytest` instead of bare `pytest`) before writing the file. The `lint`/`type_check`/`format_check` commands point at wrapper scripts under `scripts/` (copied by install.sh from `templates/scripts/`) that check both the backend and the frontend — confirm those scripts' underlying commands (`ruff`, `eslint`, etc.) are actually installed, not just that the script file exists.

4. **Confirm git wiring.** Check `git config core.hooksPath` is set to `.githooks`; set it if not.

5. **Vendor the planning skills.** Run `npx skills@latest add mattpocock/skills`, selecting the 11 skills from Phase 2, **Copy mode** (never Symlink — same reasoning as Phase 2: symlinks break the moment this repo is cloned elsewhere). Then run `/setup-matt-pocock-skills`, offering **local markdown** (issues as files under `.scratch/<feature>/` — no external setup, works immediately) or **GitHub Issues** (if the app repo has a GitHub remote) as the issue-tracker choice; default to whichever `setup-matt-pocock-skills`'s own exploration step already detects from `git remote -v`, otherwise recommend local markdown.

6. **Offer the devcontainer setup.** If `docker/Dockerfile.<stack>` and `docker/docker-compose.<stack>.yml` exist (copied by install.sh — see `docs/adr/0003-two-containers-not-two-users.md`), ask whether this app will run the AFK implementer in a container. If yes: confirm `docker/allowed-domains.txt`'s git-remote entries match the app's actual remote host (defaults to GitHub) and flag clearly if the remote is SSH-based, since the egress proxy only covers HTTPS. Offer to run `docker compose -f docker/docker-compose.<stack>.yml build` to confirm the images build. Don't edit the app's own unrelated Dockerfiles/compose files if it has them — this is a self-contained setup under `docker/`, not a merge into existing infra.

7. **Report and stop.** Summarize what was configured, what's still manual (the Docker merge, if declined), and that `/to-tickets` is the next step once a PRD exists.

## What this skill does not do

It doesn't write PRDs, tickets, or TRDs, and it doesn't touch source code beyond the greenfield scaffold in step 2. Its only job is turning a freshly-installed harness into a correctly-configured one.
