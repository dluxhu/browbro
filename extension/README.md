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
- `window.open` with no window features (a popup with features stays in the app).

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

## Check

`node extension/decide.test.js` checks which links are caught.

## Chrome Web Store

The store gives the extension its own ID. To publish: remove `key` from
`manifest.json`, upload, then add the store ID to
`LinkHostInstaller.extensionIDs` (keep the unpacked ID for development).
