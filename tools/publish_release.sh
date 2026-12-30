#!/usr/bin/env bash
# Publish a new release with one command: test gate, version bump, commit, tag, push,
# then watch the Android Release workflow and verify the APK on the GitHub Release.
#
# Usage:
#   tools/publish_release.sh [options] <version>
#
#   <version>      Release version, e.g. 1.0.1 (tag will be v1.0.1)
#
# Options:
#   --dry-run      Validate everything and run tests, but do not commit/push/tag
#   --no-tests     Skip the local test gate (not recommended)
#   -y, --yes      Do not ask for confirmation before pushing
#   -h, --help     Show this help
#
# Requirements: git, gh (authenticated with repo write access), godot 4.8 in PATH
# (or GODOT_BIN=...), and the ANDROID_KEYSTORE_* GitHub Actions secrets already set.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

GODOT_BIN="${GODOT_BIN:-godot}"
WORKFLOW_FILE="android-release.yml"
PRESET_FILE="$ROOT/export_presets.cfg"
REQUIRED_SECRETS=(ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS)

DRY_RUN=0
RUN_TESTS=1
ASSUME_YES=0
VERSION=""

info() { echo "[publish] $*"; }
warn() { echo "[publish] warning: $*" >&2; }
die() { echo "[publish] error: $*" >&2; exit 1; }

usage() {
	sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
	case "$1" in
		--dry-run) DRY_RUN=1 ;;
		--no-tests) RUN_TESTS=0 ;;
		-y|--yes) ASSUME_YES=1 ;;
		-h|--help) usage; exit 0 ;;
		-*) die "unknown option: $1 (try --help)" ;;
		*)
			[ -z "$VERSION" ] || die "multiple versions given: '$VERSION' and '$1'"
			VERSION="$1"
			;;
	esac
	shift
done

[ -n "$VERSION" ] || { usage >&2; exit 2; }
VERSION="${VERSION#v}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ ]] || die "invalid version '$VERSION' (expected X.Y.Z, e.g. 1.0.1)"
TAG="v$VERSION"

# --- tools and repo ---------------------------------------------------------
command -v git >/dev/null 2>&1 || die "git not found"
command -v gh >/dev/null 2>&1 || die "gh CLI not found (install GitHub CLI and run 'gh auth login')"
gh auth status >/dev/null 2>&1 || die "gh is not authenticated (run 'gh auth login')"
[ -f "$PRESET_FILE" ] || die "missing export_presets.cfg"
grep -q '^name="Android"$' "$PRESET_FILE" || die "Android export preset not found in export_presets.cfg"
if [ "$RUN_TESTS" -eq 1 ]; then
	command -v "$GODOT_BIN" >/dev/null 2>&1 || die "godot not found (set GODOT_BIN=/path/to/godot)"
fi

BRANCH="$(git rev-parse --abbrev-ref HEAD)"
[ "$BRANCH" = "main" ] || die "must be on branch main (currently: $BRANCH)"

if [ -n "$(git status --porcelain)" ]; then
	git status --short >&2
	die "working tree is not clean; commit or stash your changes first"
fi

info "fetching origin..."
git fetch --quiet --tags origin

if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null 2>&1; then
	die "tag $TAG already exists locally"
fi
if [ -n "$(git ls-remote --tags origin "refs/tags/$TAG")" ]; then
	die "tag $TAG already exists on origin"
fi
if ! git merge-base --is-ancestor origin/main HEAD 2>/dev/null; then
	die "local main is behind origin/main (or diverged); pull/rebase first"
fi

# --- GitHub secrets check ---------------------------------------------------
SECRETS_RAW="$(gh secret list 2>/dev/null | awk '{print $1}' || true)"
if [ -z "$SECRETS_RAW" ]; then
	warn "could not list GitHub secrets; make sure these exist: ${REQUIRED_SECRETS[*]}"
else
	for s in "${REQUIRED_SECRETS[@]}"; do
		case $'\n'"$SECRETS_RAW"$'\n' in
			*$'\n'"$s"$'\n'*) ;;
			*) die "missing GitHub Actions secret: $s (set it with 'gh secret set $s')" ;;
		esac
	done
	info "GitHub Actions secrets present"
fi

# --- local test gate --------------------------------------------------------
run_tests() {
	local log
	log="$(mktemp)"
	trap 'rm -f "$log"' RETURN
	info "running local test gate (use --no-tests to skip)..."
	local t
	for t in test_farm_generator test_pizzeria_generator test_cafeteria_generator test_hotel_generator test_carwash_generator test_bakery_generator test_supermarket_generator test_carpentry_generator test_laundry_generator test_gasstation_generator test_schedule; do
		if ! "$GODOT_BIN" --headless --path "$ROOT" -s "tests/$t.gd" >"$log" 2>&1; then
			tail -n 25 "$log" >&2 || true
			die "test failed: tests/$t.gd"
		fi
		info "  ok  tests/$t.gd"
	done
	local s
	for s in smoke_farm_game smoke_pizzeria_game smoke_cafeteria_game smoke_hotel_game smoke_carwash_game smoke_bakery_game smoke_supermarket_game smoke_carpentry_game smoke_laundry_game smoke_gasstation_game; do
		if ! "$GODOT_BIN" --headless --path "$ROOT" "tests/$s.tscn" >"$log" 2>&1; then
			tail -n 25 "$log" >&2 || true
			die "smoke test failed: tests/$s.tscn"
		fi
		info "  ok  tests/$s.tscn"
	done
}
if [ "$RUN_TESTS" -eq 1 ]; then
	run_tests
else
	warn "local test gate skipped (--no-tests)"
fi

# --- plan / confirmation ----------------------------------------------------
CUR_CODE="$(grep -m1 '^version/code=' "$PRESET_FILE" | cut -d= -f2)"
CUR_NAME="$(grep -m1 '^version/name=' "$PRESET_FILE" | cut -d'"' -f2)"
NEW_CODE=$((CUR_CODE + 1))
HEAD_SHA="$(git rev-parse --short HEAD)"

if [ "$DRY_RUN" -eq 1 ]; then
	info "dry run: no files, commits, tags or pushes will be changed"
	info "would set export_presets.cfg: version/name=$VERSION, version/code=$CUR_CODE -> $NEW_CODE"
	info "would commit 'chore(release): $TAG' on main"
	info "would push main to origin"
	info "would create and push tag $TAG (at the new commit)"
	info "would watch workflow $WORKFLOW_FILE and verify GitHub Release $TAG with its APK"
	info "dry run OK"
	exit 0
fi

info "planned release: $TAG (current preset version: $CUR_NAME, code $CUR_CODE -> $NEW_CODE, head $HEAD_SHA)"
if [ "$ASSUME_YES" -ne 1 ]; then
	read -r -p "Publish $TAG? This commits, pushes main, pushes tag $TAG and triggers GitHub Actions. [y/N] " answer
	case "$answer" in
		y|Y|yes|YES) ;;
		*) die "aborted" ;;
	esac
fi

# --- bump, commit, push -----------------------------------------------------
sed -i "s/^version\/name=.*/version\/name=\"$VERSION\"/" "$PRESET_FILE"
sed -i "s/^version\/code=.*/version\/code=$NEW_CODE/" "$PRESET_FILE"
git add "$PRESET_FILE"
if git diff --cached --quiet; then
	warn "export_presets.cfg unchanged; tagging current HEAD without a release commit"
	RELEASE_SHA="$(git rev-parse --short HEAD)"
else
	git commit -q -m "chore(release): $TAG"
	RELEASE_SHA="$(git rev-parse --short HEAD)"
fi
info "release commit: $RELEASE_SHA"

info "pushing main..."
git push origin main

info "creating and pushing tag $TAG..."
git tag "$TAG"
git push origin "$TAG"

# --- watch workflow ---------------------------------------------------------
info "waiting for GitHub Actions run for $TAG..."
RUN_ID=""
for _ in $(seq 1 20); do
	RUN_ID="$(gh run list --workflow "$WORKFLOW_FILE" --event push --limit 15 \
		--json databaseId,headBranch,createdAt \
		-q "[.[] | select(.headBranch==\"$TAG\")] | .[0].databaseId" 2>/dev/null || true)"
	[ -n "$RUN_ID" ] && break
	sleep 3
done
if [ -z "$RUN_ID" ]; then
	die "could not find a GitHub Actions run for tag $TAG; check https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/actions"
fi
info "run: https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/actions/runs/$RUN_ID"

if ! gh run watch "$RUN_ID" --exit-status --interval 10; then
	echo "--- failed steps (tail) ---" >&2
	gh run view "$RUN_ID" --log-failed 2>/dev/null | tail -n 40 >&2 || true
	die "workflow run $RUN_ID failed; inspect: gh run view $RUN_ID --log-failed"
fi
info "workflow run succeeded"

# --- verify GitHub Release --------------------------------------------------
RELEASE_JSON=""
for _ in $(seq 1 10); do
	RELEASE_JSON="$(gh release view "$TAG" --json url,assets \
		-q '"\(.url)\n" + (.assets | map("\(.name) (\(.size) bytes)") | join("\n"))' 2>/dev/null || true)"
	[ -n "$RELEASE_JSON" ] && break
	sleep 2
done

if [ -z "$RELEASE_JSON" ]; then
	warn "workflow succeeded but GitHub Release $TAG was not found (was it a tag push?)"
else
	info "release published:"
	while IFS= read -r line; do
		[ -n "$line" ] && info "  $line"
	done <<< "$RELEASE_JSON"
fi
info "done: $TAG"
