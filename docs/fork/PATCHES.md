# Fork patches

Source of truth for the fork's patches. Only the `dlux/fork-setup` branch edits this file.

- Upstream: [tiagomoraes/browbro](https://github.com/tiagomoraes/browbro).
- Mirror branches: `develop` (upstream's default branch) and `main`. Fast-forward only.
- `upstream-stable`: `v0.1.9`.
- Branch prefix: `dlux/`.
- Front page: `.github/README.md`. GitHub shows it on the default branch only. The default
  branch stays `develop` until the first release; then `release/latest` becomes the default
  branch and shows this page.
- Release name: `v<upstream version>-dlux.<N>`, for example `v0.1.9-dlux.1`. Release branch
  `release/<upstream version>-dlux.<N>`; `release/latest` points at the newest one.
- Check command for every patch (Xcode, no signing):
  `xcodegen generate && xcodebuild -scheme BrowBro build CODE_SIGNING_ALLOWED=NO`.

## Release order

1. `dlux/current-space-window`
2. `dlux/app-link-catcher`
3. `dlux/fork-setup`

## dlux/current-space-window

- Base: `upstream-stable`
- Kind: upstream candidate
- What it does: keeps macOS from switching Spaces when BrowBro opens a link. Settings ›
  Behavior: "Open the link on a currently visible Space" (on by default, no permission)
  uses a browser window on a visible Space, or opens a new window. "Only on the current
  display" (off by default) limits the search to the display of the frontmost window and
  opens a new window there. Only when the user turns it on, BrowBro asks each running
  browser for Automation (a stopped browser is asked on its first link). A refused
  browser keeps the plain behaviour. Scripted placement works with Chromium browsers and
  Safari; Firefox opens a new window.
- Fork PR: [#5](https://github.com/dluxhu/browbro/pull/5)
- Upstream state: offered as [tiagomoraes/browbro#53](https://github.com/tiagomoraes/browbro/pull/53)
  (head `feat/current-space-window-2`). Changes asked on 2026-12-29: the window choice is
  wrong when the browser has more than one profile.
- Files: `CHANGELOG.md`, `Resources/Info.plist`, `Sources/BrowserLauncher.swift`,
  `Sources/BrowserScript.swift`, `Sources/Preferences.swift`, `Sources/SettingsView.swift`,
  `Sources/SpaceWindows.swift`, `packaging/notarize/BrowBro.entitlements`,
  `scripts/check-space-windows.sh`, `scripts/check-space-windows/main.swift`
- Check: `scripts/check-space-windows.sh`, then the check command above.

## dlux/app-link-catcher

- Base: `upstream-stable`
- Kind: upstream candidate
- What it does: links clicked in an installed web app (PWA) window of Chrome or Brave go to
  BrowBro. A small browser extension (`extension/`, loaded unpacked) catches the link and
  sends it to a native messaging host in BrowBro.app. It takes a link only during a real
  click, one link per click. BrowBro writes the host manifest for Chrome, Brave, Edge and
  Vivaldi at each launch. Direct build only.
- Fork PR: [#6](https://github.com/dluxhu/browbro/pull/6) (draft)
- Upstream state: offered as [tiagomoraes/browbro#52](https://github.com/tiagomoraes/browbro/pull/52)
  (head `feat/app-link-catcher`). Changes asked on 2026-12-29: a security problem, any script
  on a page in an app window can send a link to BrowBro. Fix pushed to the upstream branch on
  2027-01-01 (a link only during a real click), with a "Web app links" setting, off by default.
  The fork branch has the same click check, without the setting.
- Files: `CHANGELOG.md`, `LinkHost/main.swift`, `Sources/AppDelegate.swift`,
  `Sources/LinkHostInstaller.swift`, `extension/` (`README.md`, `background.js`,
  `content.js`, `debug.js`, `decide.js`, `decide.test.js`, `e2e.test.mjs`, `main.js`,
  `manifest.json`),
  `packaging/notarize/notarize-release.sh`, `project.yml`
- Check: `node extension/decide.test.js`, then
  `CHROME=<Chrome for Testing binary> node extension/e2e.test.mjs`, then the check command above.

## dlux/fork-setup

- Base: `upstream-stable`
- Kind: fork-only (never offered upstream)
- What it does: the fork's front page, this patch list and the local build script.
- Fork PR: [#4](https://github.com/dluxhu/browbro/pull/4)
- Upstream state: not offered (fork-only)
- Files: `.github/README.md`, `docs/fork/PATCHES.md`, `scripts/fork-release.sh`
- Check: `bash -n scripts/fork-release.sh`.

## Follow a new upstream stable release

1. Fast-forward `develop` and `main` to upstream.
2. Move `upstream-stable` to the newest stable tag.
   On `dlux/fork-setup`, change the `upstream-stable` version at the top of this file to that tag.
3. Merge that tag into each patch branch, in release order. Run the branch's check (in its
   section above).
4. Push the branches.

## Cut a release

Only on the owner's word. Start `release/<version>-dlux.<N>` at the stable tag. Add one commit
per branch in release order: its net change against its merge base with the tag. Build, tag
`v<version>-dlux.<N>`, move `release/latest`. Nothing is pushed without the owner's go-ahead.
After the first release is pushed, set `release/latest` as the repo's default branch
(Settings › General). Later releases only move `release/latest`.

## Local build

`scripts/fork-release.sh <N>` makes a local build `<version>-dlux.<N>`, for one Mac only. It
never pushes, never tags and publishes nothing. Run it from any checkout of this repo, with
Xcode and `xcodegen`. No Apple certificate is necessary.

1. It fetches `origin` and starts the local branch `local/release-<version>-dlux.<N>` at
   `origin/upstream-stable`, in a temporary worktree. `<version>` comes from the tag there.
2. It adds one commit per branch of "Release order" above (read from
   `origin/dlux/fork-setup`): the net change of `origin/<branch>` against its merge base with
   `upstream-stable`. `CHANGELOG.md` entries merge as a union. Another conflict stops it.
   If `FORK_PATCHES_DIR` names a folder, it then applies each `*.patch` file there
   (`git format-patch` output) in name order, one commit per file. It stops if the folder is
   missing, has no `*.patch` file, or a patch does not apply. `BUILD.txt` lists each file with
   its SHA-256. Unset: no local patches.
3. It adds one release commit:
   - `Resources/Info.plist`: removes `SUFeedURL` (the official appcast) and sets
     `SUEnableAutomaticChecks` to false.
   - `project.yml`: the BrowBro target builds without the `SPARKLE` condition and does not
     link the Sparkle package. The updater, the update rows of the menu and the Updates
     group of Settings are not in the app. The build stops if the app contains or links
     Sparkle.
   - `extension/manifest.json`: `version_name` `<extension version>-dlux.<N>`.
4. It builds Release, universal, ad hoc signed, with app version `<version>-dlux.<N>`. The
   build number (`CFBundleVersion`) and the bundle id do not change.
5. It writes `BrowBro.app`, `BrowBro-<version>-dlux.<N>.zip` and `BUILD.txt` to
   `build/release/<version>-dlux.<N>/` of the main checkout (`FORK_RELEASE_OUT` changes it).
   `BUILD.txt` and the output list the head of each branch.

It stops if the output folder exists, if `upstream-stable` is not at a stable tag, or if an
edit in step 3 does not find its code. The local branch stays for traceability. Delete it
with `git branch -D local/release-<version>-dlux.<N>`.

Install on a Mac. The official copy is replaced. First run
`scripts/fork-release.sh <N>`. Then set `out` to the folder that its last line shows (an absolute path), and run:

```sh
(
  set -e
  out="<output folder>"
  # A run that stopped after the backup step left the app only in the backup.
  [ -e /Applications/BrowBro.app ] || [ ! -e /Applications/.BrowBro-old.app ] ||
    mv /Applications/.BrowBro-old.app /Applications/BrowBro.app
  rm -rf /Applications/.BrowBro-new.app /Applications/.BrowBro-old.app
  ditto "$out/BrowBro.app" /Applications/.BrowBro-new.app
  pkill -x BrowBro || true
  while pgrep -x BrowBro >/dev/null; do sleep 0.2; done
  [ ! -e /Applications/BrowBro.app ] || mv /Applications/BrowBro.app /Applications/.BrowBro-old.app
  mv /Applications/.BrowBro-new.app /Applications/BrowBro.app ||
    { mv /Applications/.BrowBro-old.app /Applications/BrowBro.app; exit 1; }
  rm -rf /Applications/.BrowBro-old.app
  open /Applications/BrowBro.app
)
```

The block stops at the first failure and can run again. It keeps the installed app until the
new copy is in place. To go back to the official app, install it again from its download page.

The bundle id is `cloud.tiagomoraes.browbro` from upstream `v0.1.8` (it was `so.aca.browbro`).
The first install over a build with the old id:

- At the first launch, upstream's `LegacySettings` copies the settings of `so.aca.browbro`
  that the new id does not have yet. It does this only while onboarding is not done under
  the new id: after onboarding in a `v0.1.8` or later build, nothing is copied. It does not
  copy "Open the link on a currently visible Space" (back to on) and "Only on the current
  display" (back to off). A saved ⌃ (Control) trigger key becomes ⌥ (Option): `v0.1.9`
  removed ⌃.
- macOS treats the build as a different app. Onboarding asks to set BrowBro as the default
  browser again. Turn "Launch at login" on again in Settings.
- The browser extension keeps working: the native messaging host name (`so.aca.browbro`),
  the helper path and the extension ID do not depend on the bundle id.

Permissions after an install: macOS keys each grant to the code signature. An ad hoc build
has a new signature each time, so macOS asks again for Automation and for each browser data
folder. "Launch at login" (`SMAppService.mainApp`) starts the app at
`/Applications/BrowBro.app`, so it starts this build. If the switch in Settings shows off,
turn it on again.
