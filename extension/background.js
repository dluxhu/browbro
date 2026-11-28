// Passes a caught link to BrowBro's native messaging host.
// The host checks the URL again: it accepts only http and https.
const HOST = "so.aca.browbro";

chrome.runtime.onMessage.addListener((msg, sender, reply) => {
  chrome.runtime.sendNativeMessage(HOST, { url: String(msg.url) }, (r) => {
    const ok = !chrome.runtime.lastError && r?.ok === true;
    // No user gesture is needed here, so a late failure still opens the tab.
    if (!ok && msg.newTab) chrome.tabs.create({ url: String(msg.url) });
    reply({ ok });
  });
  return true;
});
