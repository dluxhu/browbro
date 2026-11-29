# BrowBro App Links (browser extension)

Chrome and Brave send each link that leaves an installed web app window (a PWA,
or "Open as window") straight to their own last-used window. The link never
reaches macOS, so BrowBro never sees it. This extension catches those links in
app windows and hands them to BrowBro through native messaging.

It acts only in app windows (`display-mode` standalone, minimal-ui or
window-controls-overlay). It catches:

- a click on a link to another site (same-page navigation, top frame only);
- a link that opens a new tab or window: `target=_blank`, Cmd-, Ctrl-, Shift- or
  middle-click;
- `window.open` with no window features (a popup with features stays in the app);
- a blank new tab that the page then sends to a URL (`window.open("")` followed by a
  `<meta http-equiv="refresh">` or a `location` change), as Closure's `goog.window.open` does
  for `noreferrer` links (Gmail).

When BrowBro does not answer, the browser opens the link as it does without the extension.

## Install (unpacked)

1. Install and start BrowBro (direct build, not the App Store build). At each
   launch it writes the native host manifest `so.aca.browbro.json` into the
   `NativeMessagingHosts` folder of each Chromium browser that has run once.
   If a browser has never run, start it once, then restart BrowBro so it writes the manifest.
2. Open `chrome://extensions` (Brave: `brave://extensions`), turn on Developer mode,
   click "Load unpacked" and select this folder.
3. The extension ID must be `bgppbdpkeegpijkmddkaoekjmpppgdbj`. The `key` in
   `manifest.json` fixes it.

## Diagnostics

An unpacked install logs with the prefix `[browbro]` (a store install does not log).

- The app window: press Cmd-Option-I in it, open Console, type `browbro` in the filter.
  Each page load logs `content script loaded … app window: true`. A click on a link logs
  `click seen`, then `link click … caught: true|false`. A `window.open` logs its URL, target
  and features. A caught link logs `hand-off` and `hand-off result`.
  `click seen` without `link click`: the page stopped or cancelled the click.
  No `content script loaded` line: the extension does not run in the page.
- The background: `brave://extensions` (or `chrome://extensions`) › BrowBro App Links ›
  Inspect views: service worker › Console: `link from tab …` and `host reply: ok|failed <error>`.
  The toolbar badge counts hand-offs; a red `!` means the last one failed (pin the extension
  to see it in a normal window).
- The host and BrowBro:
  `log show --last 10m --info --predicate 'subsystem == "so.aca.browbro"'` shows
  `started by chrome-extension://…`, `opened|refused: …` and the manifests BrowBro wrote.

## Check

`node extension/decide.test.js` checks which links are caught.

## Chrome Web Store

The store gives the extension its own ID. To publish: remove `key` from
`manifest.json`, upload, then add the store ID to
`LinkHostInstaller.extensionIDs` (keep the unpacked ID for development).
