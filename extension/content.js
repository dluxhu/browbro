// Runs in every page. Acts only when the page is in an installed app window.
const appWindow = matchMedia(
  "(display-mode: standalone), (display-mode: minimal-ui), (display-mode: window-controls-overlay)"
);
let caught = false; // One hand-off per user action: the page's own window.open for the same click is dropped.

function handOff(link) {
  caught = true;
  setTimeout(() => (caught = false));
  const fallBack = () => (link.newTab ? window.open(link.url, "_blank", "noopener") : location.assign(link.url));
  try {
    chrome.runtime.sendMessage(link, (r) => {
      if (chrome.runtime.lastError || !r || !r.ok) fallBack();
    });
  } catch {
    fallBack(); // The extension was reloaded or removed.
  }
}

function onClick(e) {
  if (!appWindow.matches || e.defaultPrevented || caught) return;
  const a = e.composedPath().find((n) => n instanceof HTMLAnchorElement || n instanceof SVGAElement);
  if (!a) return;
  const link = decideClick(
    e,
    { href: a.href.baseVal ?? a.href, target: a.target.baseVal ?? a.target, download: a.getAttribute("download") },
    location.href,
    window === window.top
  );
  if (!link) return;
  e.preventDefault();
  handOff(link);
}

addEventListener("click", onClick, true);
addEventListener("auxclick", onClick, true);

document.addEventListener("browbro:open", (e) => {
  if (!appWindow.matches) return;
  if (caught) return e.preventDefault();
  const [url, target, features] = JSON.parse(e.detail);
  const link = decideOpen(url, target, features, location.href);
  if (!link) return;
  e.preventDefault();
  handOff(link);
});
