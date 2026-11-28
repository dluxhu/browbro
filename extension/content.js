// Runs in every page. Acts only when the page is in an installed app window.
const appWindow = matchMedia(
  "(display-mode: standalone), (display-mode: minimal-ui), (display-mode: window-controls-overlay)"
);
let caught = false; // A link click after the page's own window.open in the same click is dropped.

// `from` has the rel and referrerPolicy of the original link.
function handOff(link, from) {
  caught = true;
  setTimeout(() => (caught = false));
  // The browser's own behaviour: a detached link keeps rel and referrer policy, and window listeners never see its click.
  const fallBack = () => {
    const a = document.createElement("a");
    a.href = link.url;
    a.rel = from.rel;
    a.referrerPolicy = from.referrerPolicy;
    a.target = link.newTab ? "_blank" : "_self";
    a.click();
  };
  try {
    // On a host failure the background opens a new-tab link itself (see background.js).
    chrome.runtime.sendMessage(link, (r) => {
      if (chrome.runtime.lastError || !r || (!r.ok && !link.newTab)) fallBack();
    });
  } catch {
    fallBack(); // The extension was reloaded or removed.
  }
}

// Bubble phase on window: the page's own handlers run first and can cancel the click.
function onClick(e) {
  if (!appWindow.matches || e.defaultPrevented) return;
  const a = e.composedPath().find((n) => n instanceof HTMLAnchorElement || n instanceof SVGAElement);
  if (!a) return;
  const href = a instanceof SVGAElement ? new URL(a.href.baseVal, document.baseURI).href : a.href;
  const target = (a instanceof SVGAElement ? a.target.baseVal : a.target) || document.querySelector("base[target]")?.target || "";
  const link = decideClick(e, { href, target, download: a.getAttribute("download") }, location.href, window === window.top);
  if (!link) return;
  e.preventDefault();
  if (!caught) handOff(link, { rel: a.getAttribute("rel") || "", referrerPolicy: a.getAttribute("referrerpolicy") || "" });
}

addEventListener("click", onClick);
addEventListener("auxclick", onClick);

document.addEventListener("browbro:open", (e) => {
  if (!appWindow.matches) return;
  const [url, target, features] = JSON.parse(e.detail);
  const link = decideOpen(url, target, features, document.baseURI);
  if (!link) return;
  e.preventDefault();
  handOff(link, { rel: /noreferrer/i.test(features) ? "noreferrer" : "", referrerPolicy: "" });
});
