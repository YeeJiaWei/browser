function (args, cmcp) {
  // Returns a JSON list of the visible elements a user could name: controls, headings, images with alt text and landmarks.
  const maxEntries = Number(args.max_entries) || 400;
  const maxChars = Number(args.max_chars) || 40000;
  const LANDMARKS = new Set(['banner', 'navigation', 'main', 'complementary', 'contentinfo', 'form', 'region', 'search', 'dialog']);
  const SKIP = new Set(['SCRIPT', 'STYLE', 'NOSCRIPT', 'TEMPLATE', 'META', 'LINK', 'HEAD']);
  const found = [];

  // Tells whether the user can name an element in a description.
  const wanted = (el, role) => {
    if (cmcp.interactive(el) || role === 'heading' || LANDMARKS.has(role)) return true;
    return el.tagName === 'IMG' && !!el.getAttribute('alt');
  };

  // Returns the distance in pixels between an element's box and the viewport.
  const distanceFromViewport = (r) => {
    if (r.bottom < 0) return -r.bottom;
    if (r.top > innerHeight) return r.top - innerHeight;
    return 0;
  };

  // Collects the wanted visible elements under a root, shadow roots included.
  const walk = (root) => {
    for (const el of root.querySelectorAll('*')) {
      if (SKIP.has(el.tagName)) continue;
      const role = cmcp.role(el);
      if (!wanted(el, role)) continue;
      if (cmcp.isHidden(el) || el.closest('[aria-hidden=true]')) continue;
      const r = el.getBoundingClientRect();
      if (r.width === 0 && r.height === 0) continue;
      found.push({ el, role, r, order: found.length, distance: distanceFromViewport(r) });
    }
    for (const el of root.querySelectorAll('*')) if (el.shadowRoot) walk(el.shadowRoot);
  };

  // Builds the entry of one element; a password value is never read.
  const entry = ({ el, role, r }) => {
    const tag = el.tagName.toLowerCase();
    const name = cmcp.name(el);
    const out = { ref: cmcp.register(el), role, name, x: Math.round(r.left + r.width / 2), y: Math.round(r.top + r.height / 2) };
    const label = cmcp.clean(el.labels && el.labels.length ? Array.from(el.labels).map((l) => l.innerText).join(' ') : '', 100);
    if (label && label !== name) out.label = label;
    const placeholder = el.getAttribute('placeholder');
    if (placeholder) out.placeholder = cmcp.clean(placeholder, 100);
    const title = el.getAttribute('title');
    if (title && cmcp.clean(title, 100) !== name) out.title = cmcp.clean(title, 100);
    if (tag === 'a' && el.getAttribute('href')) out.href = cmcp.clean(el.getAttribute('href'), 80);
    if (tag === 'input') out.type = (el.type || 'text').toLowerCase();
    if (['input', 'textarea', 'select'].includes(tag) && el.type !== 'password' && el.value && out.type !== 'checkbox' && out.type !== 'radio') {
      out.value = cmcp.clean(el.value, 40);
    }
    return out;
  };

  if (document.body) walk(document.body);
  found.sort((a, b) => a.distance - b.distance || a.order - b.order);
  const kept = [];
  let size = 0;
  for (const item of found) {
    if (kept.length >= maxEntries) break;
    const e = entry(item);
    const length = JSON.stringify(e).length + 1;
    if (size + length > maxChars) break;
    size += length;
    kept.push({ e, order: item.order });
  }
  kept.sort((a, b) => a.order - b.order);
  return JSON.stringify(kept.map((k) => k.e));
}
