#!/usr/bin/env bash
#
# Local fork build. Never pushes, never tags, never publishes.
#
#   scripts/fork-release.sh <N>
#
# 1. Starts the local branch local/release-<version>-dlux.<N> at upstream-stable,
#    in a temporary worktree.
# 2. Adds one commit per patch branch, in the "Release order" of
#    docs/fork/PATCHES.md: the net change of the branch against its merge base
#    with upstream-stable.
# 3. Adds one release commit: extension version_name, Sparkle off.
# 4. Builds Release, ad hoc signed, with app version <version>-dlux.<N>.
# 5. Writes BrowBro.app, a zip and BUILD.txt (branch heads) to the output folder.
#
# Environment:
#   FORK_REMOTE      remote with the patch branches (default: origin)
#   FORK_RELEASE_OUT output folder (default: <main checkout>/build/release/<version>)
#
set -euo pipefail

die() { echo "fork-release: $*" >&2; exit 1; }

N=${1:-}
[[ $N =~ ^[1-9][0-9]*$ ]] || die "usage: scripts/fork-release.sh <N>  (N = 1, 2, ...)"

REMOTE=${FORK_REMOTE:-origin}
common=$(git rev-parse --path-format=absolute --git-common-dir)
main_root=$(dirname "$common")
cd "$main_root"

echo "▶ Fetching ${REMOTE}…"
git fetch -q "$REMOTE"

base="$REMOTE/upstream-stable"
tag=$(git describe --tags --exact-match "$base" 2>/dev/null) || die "$base is not at a tag"
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "$base is at $tag, not a stable release tag"
version="${tag#v}-dlux.$N"
branch="local/release-$version"
out=${FORK_RELEASE_OUT:-$main_root/build/release/$version}
while [[ $out == ?*/ ]]; do out=${out%/}; done
[[ $out == /* ]] || out=$main_root/$out
[[ ! -e $out ]] || die "$out exists; remove it or choose another N"

# The release order comes from the fork-setup branch that this build includes.
order=()
while IFS= read -r b; do order+=("$b"); done < <(
  git show "$REMOTE/dlux/fork-setup:docs/fork/PATCHES.md" |
    awk '/^## Release order/ { on = 1; next } /^## / { on = 0 } on' |
    sed -n 's/^[0-9][0-9]*\. `\(dlux\/[^`]*\)`.*/\1/p')
[[ ${#order[@]} -gt 0 ]] || die "no release order in docs/fork/PATCHES.md"

wt=$(mktemp -d "${TMPDIR:-/tmp}/browbro-release.XXXXXX")
cleanup() { git worktree remove --force "$wt" 2>/dev/null || rm -rf "$wt"; rm -f "$wt.attributes"; }
trap cleanup EXIT

echo "▶ $branch at $tag ($(git rev-parse --short "$base"))"
git worktree add -q -B "$branch" "$wt" "$base"
# Each patch adds its own CHANGELOG entry at the same place: keep all of them.
attrs="$wt.attributes"
echo "CHANGELOG.md merge=union" >"$attrs"
commit() { git -C "$wt" -c commit.gpgsign=false commit -q --no-verify "$@"; }

heads=()
for b in "${order[@]}"; do
  head=$(git rev-parse "$REMOTE/$b") || die "no branch $REMOTE/$b"
  mb=$(git merge-base "$base" "$head")
  heads+=("$b $head")
  # git apply refuses an empty patch, for example a branch that upstream took.
  if git diff --quiet "$mb" "$head"; then
    echo "  $b $head (no change)"
    continue
  fi
  git -C "$wt" diff --binary "$mb" "$head" | git -C "$wt" -c core.attributesFile="$attrs" -c rerere.enabled=false apply --index --3way ||
    die "$b does not apply on top of the branches before it"
  if git -C "$wt" diff --cached --quiet; then
    echo "  $b $head (no change)"
    continue
  fi
  commit -m "$b at ${head:0:12}" -m "Squash of $b ($head) against $(git rev-parse --short "$mb")."
  echo "  $b $head"
done

echo "▶ Release commit: version, Sparkle off"
# Each edit is checked; a patch that moves the edited code stops the build here.
manifest="$wt/extension/manifest.json"
if [[ -f $manifest ]]; then
  perl -0pi -e 's/^(\s*)"version": "([^"]*)",\n/$1"version": "$2",\n$1"version_name": "$2-dlux.'"$N"'",\n/m' "$manifest"
  grep -q "\"version_name\": \"[0-9.]*-dlux.$N\"" "$manifest" || die "manifest.json: version_name not set"
fi

plist="$wt/Resources/Info.plist"
/usr/libexec/PlistBuddy -c 'Delete :SUFeedURL' -c 'Set :SUEnableAutomaticChecks false' "$plist" >/dev/null ||
  die "Info.plist: Sparkle keys not found"

updater="$wt/Sources/Updater.swift"
perl -pi -e 's/startingUpdater: true, /startingUpdater: false, /' "$updater"
grep -q "startingUpdater: false, " "$updater" || die "Updater.swift: startingUpdater not found"

menu="$wt/Sources/MenuDropdownView.swift"
perl -0pi -e 's/\n[ \t]*MenuRow\(title: "Check for Updates…"\) \{\n[^\n]*\n[^\n]*checkForUpdates\(\)\n[ \t]*\}\n//' "$menu"
! grep -q 'Check for Updates' "$menu" || die "MenuDropdownView.swift: update row not removed"

settings="$wt/Sources/SettingsView.swift"
perl -ni -e 'print unless /^\s*updatesGroup\s*$/' "$settings"
[[ $(grep -c 'updatesGroup' "$settings") == 1 ]] || die "SettingsView.swift: updates group not removed"

commit -a -m "release: $version (local build, Sparkle off)" -m "\
- Info.plist: no SUFeedURL, SUEnableAutomaticChecks false.
- Updater.swift: the Sparkle updater does not start, so it never checks.
- Menu: no Check for Updates row. Settings: no Updates group.
- extension/manifest.json: version_name $version suffix."

echo "▶ Building Release (ad hoc signed)…"
(cd "$wt" && xcodegen generate --quiet)
xcodebuild -project "$wt/BrowBro.xcodeproj" -scheme BrowBro -configuration Release \
  -destination generic/platform=macOS \
  -derivedDataPath "$wt/build" \
  -clonedSourcePackagesDirPath "$HOME/Library/Caches/browbro-fork-release/packages" \
  MARKETING_VERSION="$version" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= \
  -quiet build

app="$wt/build/Build/Products/Release/BrowBro.app"
info="$app/Contents/Info.plist"
[[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$info") == "$version" ]] ||
  die "built app has the wrong version"
! /usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "$info" >/dev/null 2>&1 || die "built app has a feed URL"
codesign --verify --deep --strict "$app" || die "built app fails codesign --verify"

# Write to a partial folder first: an interrupted run leaves no output at $out.
rm -rf "$out.partial"
mkdir -p "$out.partial"
ditto "$app" "$out.partial/BrowBro.app"
ditto -c -k --keepParent "$out.partial/BrowBro.app" "$out.partial/BrowBro-$version.zip"
{
  echo "BrowBro $version"
  echo "branch $branch $(git rev-parse "$branch") (local only)"
  echo "base $tag $(git rev-parse "$base")"
  printf '%s\n' "${heads[@]}"
} | tee "$out.partial/BUILD.txt"
mv "$out.partial" "$out"

echo "✅ $out"
