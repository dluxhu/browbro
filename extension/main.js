// Runs in the page's world. Asks content.js (isolated world) about each window.open call.
// content.js cancels the event when it takes the link, or when it wants a blank tab held back.
(() => {
  const open = window.open;
  const ask = (...detail) =>
    !document.dispatchEvent(new CustomEvent("browbro:open", { cancelable: true, detail: JSON.stringify(detail) }));

  // Stands in for a blank new tab. Where the page then sends it goes through ask() again;
  // if content.js does not take it, the real tab opens as the page asked.
  function blankTab(target) {
    target = target || "_blank";
    const go = (url) => {
      url = String(url);
      if (!ask(url, target, "")) open.call(window, url, target);
    };
    let html = null;
    const flush = () => {
      if (html === null) return;
      const written = html;
      html = null;
      if (ask("", target, "", written)) return;
      const tab = open.call(window, "", target);
      if (tab) {
        tab.document.write(written);
        tab.document.close();
      }
    };
    const write = (text) => {
      if (html === null) setTimeout(flush);
      html = (html || "") + text;
    };
    const location = { assign: go, replace: go, set href(u) { go(u); }, get href() { return "about:blank"; } };
    return {
      closed: false,
      opener: null,
      close() {},
      focus() {},
      blur() {},
      get location() { return location; },
      set location(u) { go(u); },
      document: {
        open() { return this; },
        write: (...parts) => write(parts.join("")),
        writeln: (...parts) => write(parts.join("") + "\n"),
        close: flush,
      },
    };
  }

  window.open = function (url, target, features) {
    const args = [String(url ?? ""), String(target ?? ""), String(features ?? "")];
    if (ask(...args)) return !args[0] || args[0] === "about:blank" ? blankTab(args[1]) : null;
    return open.apply(this, arguments);
  };
})();
