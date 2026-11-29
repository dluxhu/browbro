# BrowBro (dluxhu fork)

This is a fork of [tiagomoraes/browbro](https://github.com/tiagomoraes/browbro). It adds a
small set of patches on top of the newest upstream stable release. Upstream's own
[README](../README.md) describes the app.

## Patches

| Patch | What it does | Fork PR |
|---|---|---|
| Next link only | A "Next link only" picker in the menu-bar dropdown. The next link opens in the chosen browser or Chrome profile; then routing returns to normal | [#3](https://github.com/dluxhu/browbro/pull/3) |
| Visible Space | Keeps macOS from switching Spaces when a link opens: the link opens in a browser window on a visible Space. "Only on the current display" asks each browser for Automation when it is turned on; it works with Chromium browsers and Safari (Firefox opens a new window) | [#5](https://github.com/dluxhu/browbro/pull/5) |
| App links | Links clicked in a Chrome or Brave web app (PWA) window go to BrowBro, through a small browser extension and a native messaging host (draft) | [#6](https://github.com/dluxhu/browbro/pull/6) |
| Brave profiles | Brave profiles in the picker, the same as Chrome profiles. Edge and Vivaldi profiles work the same way | [#7](https://github.com/dluxhu/browbro/pull/7) |
| Readable menu | Menu-bar dropdown labels stay readable on a dark desktop | [#8](https://github.com/dluxhu/browbro/pull/8) |
| Fork docs | This front page and the patch list (fork-only) | [#4](https://github.com/dluxhu/browbro/pull/4) |

The patch list, with the branch and base of each patch, is in
[docs/fork/PATCHES.md](../docs/fork/PATCHES.md).

## Branches

- `develop` and `main` mirror upstream. Fast-forward only.
- `upstream-stable` is the newest upstream stable release tag. All patch branches start there.
- `dlux/<name>` is one patch. Each has a fork PR against `upstream-stable`.
