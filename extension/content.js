// Runs in every page. Acts only when the page is in an installed app window.
const appWindow = matchMedia(
  "(display-mode: standalone), (display-mode: minimal-ui), (display-mode: window-controls-overlay)"
);
let caught = false; // A link click after the page's own window.open in the same click is dropped.

function handOff(link, noreferrer) {
  caught = true;
  setTimeout(() => (caught = false));
  // The browser's own behaviour: a detached link keeps rel=noreferrer, and window listeners never see its click.
  const fallBack = () => {
    const a = document.createElement("a");
    a.href = link.url;
    if (noreferrer) a.rel = "noreferrer";
    if (link.newTab) a.target = "_blank";
    a.click();
  };
  try {
    chrome.runtime.sendMessage(link, (r) => {
      if (chrome.runtime.lastError || !r || !r.ok) fallBack();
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
  const target = a instanceof SVGAElement ? a.target.baseVal : a.target;
  const link = decideClick(e, { href, target, download: a.getAttribute("download") }, location.href, window === window.top);
  if (!link) return;
  e.preventDefault();
  if (!caught) handOff(link, /\bnoreferrer\b/i.test(a.getAttribute("rel") || ""));
}

addEventListener("click", onClick);
addEventListener("auxclick", onClick);

document.addEventListener("browbro:open", (e) => {
  if (!appWindow.matches) return;
  const [url, target, features] = JSON.parse(e.detail);
  const link = decideOpen(url, target, features, document.baseURI);
  if (!link) return;
  e.preventDefault();
  handOff(link, /noreferrer/i.test(features));
});
