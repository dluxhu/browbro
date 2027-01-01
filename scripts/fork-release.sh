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
#    Then applies each *.patch of FORK_PATCHES_DIR, if set, in name order.
# 3. Adds one release commit: extension version_name, Sparkle off.
# 4. Builds Release, ad hoc signed, with app version <version>-dlux.<N>.
# 5. Writes BrowBro.app, a zip and BUILD.txt (branch heads) to the output folder.
#
# Environment:
#   FORK_REMOTE      remote with the patch branches (default: origin)
#   FORK_RELEASE_OUT output folder (default: <main checkout>/build/release/<version>)
#   FORK_PATCHES_DIR folder of local *.patch files (git format-patch) to apply after
#                    the branches, in name order (default: none)
#
set -euo pipefail

die() { echo "fork-release: $*" >&2; exit 1; }

N=${1:-}
[[ $N =~ ^[1-9][0-9]*$ ]] || die "usage: scripts/fork-release.sh <N>  (N = 1, 2, ...)"

REMOTE=${FORK_REMOTE:-origin}
patch_dir=${FORK_PATCHES_DIR:-}
if [[ -n $patch_dir ]]; then
  [[ $patch_dir == /* ]] || patch_dir=$PWD/$patch_dir
  [[ -d $patch_dir ]] || die "FORK_PATCHES_DIR $patch_dir is not a folder"
  patches=("$patch_dir"/*.patch)
  [[ -e ${patches[0]} ]] || die "FORK_PATCHES_DIR $patch_dir has no *.patch file"
fi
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

if [[ -n $patch_dir ]]; then
  for p in "${patches[@]}"; do
    git -C "$wt" -c commit.gpgsign=false am -q --3way "$p" || die "$(basename "$p") does not apply"
    heads+=("patch $(basename "$p") sha256 $(shasum -a 256 "$p" | cut -d' ' -f1)")
    echo "  patch $(basename "$p")"
  done
fi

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

# The BrowBro target builds without the SPARKLE condition and without the
# Sparkle package: every `#if SPARKLE` path (updater, menu rows, Settings group) drops out.
project="$wt/project.yml"
perl -ni -e 'print unless /^\s*- package: Sparkle\s*$/' "$project"
perl -pi -e 's/^(\s*OTHER_SWIFT_FLAGS: "\$\(inherited\)) -D SPARKLE"/$1"/' "$project"
! grep -qE 'package: Sparkle$|-D SPARKLE' "$project" || die "project.yml: Sparkle not removed"

commit -a -m "release: $version (local build, Sparkle off)" -m "\
- Info.plist: no SUFeedURL, SUEnableAutomaticChecks false.
- project.yml: BrowBro builds without SPARKLE and does not link Sparkle.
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
[[ ! -e $app/Contents/Frameworks/Sparkle.framework ]] || die "built app contains Sparkle"
! otool -L "$app/Contents/MacOS/BrowBro" | grep -q Sparkle || die "built app links Sparkle"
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
