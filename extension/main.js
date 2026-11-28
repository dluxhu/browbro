// Runs in the page's world. Asks content.js (isolated world) about each window.open call.
// content.js cancels the event when it hands the URL to BrowBro.
(() => {
  const open = window.open;
  window.open = function (url, target, features) {
    const ev = new CustomEvent("browbro:open", {
      cancelable: true,
      detail: JSON.stringify([String(url ?? ""), String(target ?? ""), String(features ?? "")]),
    });
    return document.dispatchEvent(ev) ? open.apply(this, arguments) : null;
  };
})();
