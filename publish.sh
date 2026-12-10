#!/usr/bin/env bash
# publish.sh — copy the Voodoo sources into a VoodoRobloxStuff clone and push,
# but only when every copy hashes exactly like its workspace original. The
# script publishes itself to the clone root too, so the repo copy is this file.
#
#   ./publish.sh /path/to/VoodoRobloxStuff
#
# Environment:
#   VOODOO_REPO    clone to publish into (default: ../VoodoRobloxStuff)
#   VOODOO_BRANCH  branch to push (default: main)

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${1:-${VOODOO_REPO:-$HERE/../VoodoRobloxStuff}}"
BRANCH="${VOODOO_BRANCH:-main}"

# Published paths are explicit now that the loader has its own folder.
SOURCES=(scripts/Voodoo.lua scripts/example.lua loader/loader.lua loader/bootstrap.lua README.md)
TARGETS=(Voodoo/Voodoo.lua Voodoo/example.lua Loader/loader.lua Loader/bootstrap.lua README.md)
# Paths the old layout left behind; the next publish removes them.
STALE=(Voodoo/README.md Voodoo/loader.lua)
# Published at the clone root, so the repo copy of the tool is the tested one.
SELF=publish.sh
# Every published file: workspace source and clone destination, same order.
ALL_SOURCES=("${SOURCES[@]}" "$SELF")
PATHS=("${TARGETS[@]}" "$SELF")

fail() { printf 'publish: %s\n' "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }

usage() {
	cat <<'EOF'
usage: ./publish.sh [clone-path]

Copies scripts/Voodoo.lua and scripts/example.lua into <clone>/Voodoo/,
loader/loader.lua and loader/bootstrap.lua into <clone>/Loader/, README.md to
the clone root and this script to <clone>/publish.sh. It removes the files the
old layout left in <clone>/Voodoo/, refuses unless every copy matches the
workspace byte for byte and the clone is on the published branch, then commits
and pushes.

  clone-path       clone of VoodoRobloxStuff (default: ../VoodoRobloxStuff)
  VOODOO_REPO      same, as an environment variable
  VOODOO_BRANCH    branch to publish (default: main)
  VOODOO_STRICT    set to 1 to refuse commits that do not touch Voodoo/ or publish.sh
EOF
}

case "${1:-}" in
	-h | --help)
		usage
		exit 0
		;;
esac

if command -v sha256sum >/dev/null 2>&1; then
	hash_file() { sha256sum "$1" | cut -d' ' -f1; }
	hash_stdin() { sha256sum | cut -d' ' -f1; }
elif command -v shasum >/dev/null 2>&1; then
	hash_file() { shasum -a 256 "$1" | cut -d' ' -f1; }
	hash_stdin() { shasum -a 256 | cut -d' ' -f1; }
else
	fail "need sha256sum or shasum to compare files"
fi
hash_of() { if [ -f "$1" ]; then hash_file "$1"; fi; }

# ── checks before touching anything ───────────────────────────────────────────
for source in "${SOURCES[@]}"; do
	[ -f "$HERE/$source" ] || fail "missing workspace file: $HERE/$source"
done

# scripts/Voodoo.lua carries loader/loader.lua between two markers. A stale copy
# would start an old loader, so check it before anything is copied. --check
# writes no file.
bash "$HERE/embed-loader.sh" --check || fail "scripts/Voodoo.lua does not hold the current loader; run ./embed-loader.sh"

[ -d "$REPO" ] || fail "no such clone: $REPO"
# --show-prefix is empty only at the clone root, and avoids Windows path-casing
# mismatches between git's "C:/..." and the shell's "/c/...".
prefix="$(git -C "$REPO" rev-parse --show-prefix 2>/dev/null)" || fail "not a git clone: $REPO"
[ -z "$prefix" ] || fail "not the root of a git clone: $REPO"

# HEAD is what gets pushed to $BRANCH, so a feature branch or detached HEAD would
# publish commits nobody meant to send to main.
current="$(git -C "$REPO" symbolic-ref --short -q HEAD || true)"
[ "$current" = "$BRANCH" ] || fail "the clone is on '${current:-a detached HEAD}', not '$BRANCH'; check out $BRANCH or set VOODOO_BRANCH"
[ -d "$REPO/Voodoo" ] || fail "no Voodoo/ folder in: $REPO"
[ "$(cd "$REPO" && pwd -P)" != "$(cd "$HERE" && pwd -P)" ] || fail "the clone and the workspace are the same folder"

# Copying overwrites: refuse to discard clone work that is not in HEAD and is
# not already identical to the workspace file.
for i in "${!ALL_SOURCES[@]}"; do
	path="${PATHS[$i]}"
	if [ -n "$(git -C "$REPO" status --porcelain --untracked-files=no -- "$path")" ] &&
		[ "$(hash_of "$REPO/$path")" != "$(hash_of "$HERE/${ALL_SOURCES[$i]}")" ]; then
		fail "the clone has uncommitted changes in $path; commit or discard them first"
	fi
done

# ── copy, then prove the copy is byte-identical ───────────────────────────────
copy_and_compare() { # $1 workspace file, $2 clone file, $3 label
	if ! cp -- "$1" "$2" || [ ! -f "$2" ]; then
		say "MISMATCH  $3  (copy failed)"
		return 1
	fi
	local want got
	want="$(hash_of "$1")"
	got="$(hash_of "$2")"
	if [ "$want" != "$got" ]; then
		say "MISMATCH  $3  workspace=$want repo=$got"
		return 1
	fi
}

mismatch=0
for i in "${!ALL_SOURCES[@]}"; do
	mkdir -p -- "$REPO/$(dirname -- "${PATHS[$i]}")"
	copy_and_compare "$HERE/${ALL_SOURCES[$i]}" "$REPO/${PATHS[$i]}" "${PATHS[$i]}" || mismatch=1
done
[ "$mismatch" -eq 0 ] || fail "the copy does not match the workspace; refusing to commit or push"

say "copied: ${TARGETS[*]} -> $REPO"
say "copied: $SELF -> $REPO"

# ── stage, then prove git would store the workspace bytes exactly ─────────────
cd "$REPO"
# The loader moved out of Voodoo/ in 1.8.0: drop the old copies so the repo has
# one loader, not two that drift apart.
for path in "${STALE[@]}"; do
	if [ -e "$path" ] && [ -n "$(git ls-files -- "$path")" ]; then
		git rm -q -f -- "$path" || fail "could not remove the old $path"
		say "removed: $path (moved)"
	fi
done
git add -- "${PATHS[@]}"
# A POSIX clone has to be able to run the published tool: ./publish.sh
git update-index --chmod=+x "$SELF" || fail "could not mark $SELF executable in the index"

# True only when the revision holds exactly the workspace file's bytes.
blob_matches() { # $1 workspace source, $2 revision:path
	local want got rev
	want="$(hash_of "$1")"
	got=""
	if rev="$(git rev-parse --verify -q "$2" 2>/dev/null)"; then
		got="$(git cat-file blob "$rev" | hash_stdin)"
	fi
	[ "$want" = "$got" ]
}

for i in "${!ALL_SOURCES[@]}"; do
	path="${PATHS[$i]}"
	if ! blob_matches "$HERE/${ALL_SOURCES[$i]}" ":$path"; then
		git reset -q -- "${PATHS[@]}" 2>/dev/null || true
		fail "git would store different bytes for $path (filter or line-ending change); nothing was committed or pushed, but $REPO now holds the workspace copy"
	fi
done

if git diff --cached --quiet -- "${PATHS[@]}"; then
	say "clone already matches the workspace; nothing to commit"
else
	# Commit the index, not the paths: `git commit -- <paths>` rebuilds those
	# paths from the working tree, which drops an index-only mode change such as
	# the +x on publish.sh and then fails with "nothing to commit".
	EXCLUDES=()
	for path in "${PATHS[@]}" "${STALE[@]}"; do EXCLUDES+=(":(exclude)$path"); done
	extra="$(git diff --cached --name-only -- . "${EXCLUDES[@]}")"
	if [ -n "$extra" ]; then
		git reset -q -- "${PATHS[@]}" 2>/dev/null || true
		fail "other changes are already staged ($(printf '%s' "$extra" | tr '\n' ' ')); commit or unstage them first"
	fi
	version="$(sed -n 's/^V\.Version = "\([^"]*\)".*/\1/p' "$HERE/scripts/Voodoo.lua" | head -n 1)"
	version="${version:-dev}"
	message="Publish Voodoo $version"
	if git diff --cached --quiet -- "${TARGETS[@]}"; then
		message="Publish Voodoo tooling $version"
	fi
	git commit -q -m "$message"
	say "committed $(git rev-parse --short HEAD)  $message"
fi

# ── and the commit must carry those same bytes ────────────────────────────────
for i in "${!ALL_SOURCES[@]}"; do
	blob_matches "$HERE/${ALL_SOURCES[$i]}" "HEAD:${PATHS[$i]}" || fail "committed ${PATHS[$i]} differs from the workspace; refusing to push"
done
mode="$(git ls-tree HEAD -- "$SELF" | cut -d' ' -f1)"
[ "$mode" = "100755" ] || fail "committed $SELF is mode ${mode:-missing}, not executable; refusing to push"

# ── push and confirm the remote moved ─────────────────────────────────────────
# Never smuggle unrelated local commits: list what the push will carry, and in
# strict mode refuse when the range holds a commit that does not touch Voodoo/
# or publish.sh.
# Fetch into a tracking ref explicitly: a clone made with `git init` + `git
# remote add` has no remote.origin.fetch, so a plain `git fetch origin main`
# writes only FETCH_HEAD and would silently hide the pending commits.
remote_ref="$(git ls-remote origin "refs/heads/$BRANCH" 2>/dev/null | cut -f1)" || fail "could not read origin/$BRANCH; nothing was pushed (any new commit stays local)"
unrelated=""
if [ -z "$remote_ref" ]; then
	say "note: origin/$BRANCH does not exist yet; this push creates it (no range to check)"
	ahead=0
else
	git fetch -q origin "+refs/heads/$BRANCH:refs/remotes/origin/$BRANCH" 2>/dev/null || true
	range="origin/$BRANCH..HEAD"
	if ! ahead="$(git rev-list --count "$range" 2>/dev/null)"; then
		fail "could not compare HEAD with origin/$BRANCH (fetch failed); the commit stays local, nothing was pushed"
	fi
fi
if [ "$ahead" -gt 0 ]; then
	say "commits to publish:"
	git log --oneline --no-decorate "$range" | sed 's/^/  /'
	for sha in $(git rev-list "$range"); do
		if ! git diff-tree -m --no-commit-id --name-only -r "$sha" | grep -qE "^(Voodoo/|Loader/|$SELF\$)"; then
			unrelated="$unrelated $(git rev-parse --short "$sha")"
		fi
	done
	if [ -n "$unrelated" ]; then
		if [ "${VOODOO_STRICT:-0}" = "1" ]; then
			fail "these commits do not touch Voodoo/ or publish.sh:$unrelated (VOODOO_STRICT=1); push them yourself or unset it"
		fi
		say "note: these commits do not touch Voodoo/ or publish.sh and will also be published:$unrelated"
	fi
fi

say "pushing $(git rev-parse --short HEAD) to origin/$BRANCH"
git push origin "HEAD:$BRANCH" || fail "push failed (check the network, and the clone's git credentials if it hung); the commit stays local and nothing was published"

# A push can succeed and the follow-up read still fail (upload-pack blocked,
# network drop): say so instead of dying on git's error with no context.
if ! remote="$(git ls-remote origin "refs/heads/$BRANCH" 2>/dev/null | cut -f1)"; then
	fail "pushed $(git rev-parse --short HEAD), but could not verify origin/$BRANCH; run: git ls-remote origin refs/heads/$BRANCH"
fi
[ "$remote" = "$(git rev-parse HEAD)" ] || fail "origin/$BRANCH does not match HEAD after the push"

say "published $(git rev-parse --short HEAD) to origin/$BRANCH"

# Point at the clone's own repo, not a hardcoded one: a fork publishes to itself.
origin_url="$(git config --get remote.origin.url 2>/dev/null || true)"
case "$origin_url" in
	https://github.com/*) slug="${origin_url#https://github.com/}" ;;
	git@github.com:*) slug="${origin_url#git@github.com:}" ;;
	*) slug="" ;;
esac
slug="${slug%.git}"
if [ -n "$slug" ]; then
	say "raw: https://raw.githubusercontent.com/$slug/$BRANCH/"
	say "     (Voodoo/ for the library, Loader/ for the bootstrap)"
fi
say "note: raw.githubusercontent.com caches for about five minutes; verify after that"
