// Passes a caught link to BrowBro's native messaging host.
// The host checks the URL again: it accepts only http and https.
const HOST = "so.aca.browbro";

chrome.runtime.onMessage.addListener((msg, sender, reply) => {
  chrome.runtime.sendNativeMessage(HOST, { url: String(msg.url) }, (r) => {
    reply({ ok: !chrome.runtime.lastError && r?.ok === true });
  });
  return true;
});
