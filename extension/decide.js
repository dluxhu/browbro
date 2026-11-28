// Decides which links leave an app window for BrowBro.
// Returns "same" (open instead of this page), "new" (open instead of a new tab), or null (do not catch).

function parseWeb(href, base) {
  try {
    const url = new URL(href, base);
    return url.protocol === "http:" || url.protocol === "https:" ? url : null;
  } catch {
    return null;
  }
}

// A link click. `e` has the MouseEvent fields; `a` has href, target, download.
function decideClick(e, a, base, isTop) {
  const url = parseWeb(a.href, base);
  if (!url || a.download != null || e.altKey || e.button > 1) return null;
  if (e.button === 1 || e.metaKey || e.ctrlKey || e.shiftKey) return { url: url.href, newTab: true };
  const target = (a.target || "").toLowerCase();
  if (target === "_blank") return { url: url.href, newTab: true };
  // A same-page navigation leaves the app only from the top frame and only to another site.
  if (isTop && (target === "" || target === "_self" || target === "_top") && url.origin !== new URL(base).origin) {
    return { url: url.href, newTab: false };
  }
  return null;
}

// A window.open call. A call with window features asks for a popup window, which stays in the app.
function decideOpen(href, target, features, base) {
  const url = href && parseWeb(href, base); // An empty URL opens about:blank.
  if (!url) return null;
  if (target && target.toLowerCase() !== "_blank") return null;
  const tokens = (features || "").toLowerCase().split(/[\s,]+/).filter(Boolean);
  if (tokens.some((t) => !/^(noopener|noreferrer)(=.*)?$/.test(t))) return null;
  return { url: url.href, newTab: true };
}

if (typeof module !== "undefined") module.exports = { decideClick, decideOpen };
