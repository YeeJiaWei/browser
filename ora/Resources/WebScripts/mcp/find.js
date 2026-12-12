function (args, cmcp) {
  // Returns up to `limit` visible elements whose role, name, text, label, placeholder or href contain every query word.
  const words = String(args.query).toLowerCase().split(/\s+/).filter(Boolean);
  const limit = Number(args.limit) || 20;
  // Returns the lowercase text a query is matched against.
  const haystack = (el) => {
    const parts = [cmcp.role(el), cmcp.name(el), el.getAttribute('aria-label'), el.getAttribute('placeholder'),
      el.getAttribute('title'), el.getAttribute('href'), el.getAttribute('name'), el.getAttribute('alt')];
    if (el.labels) for (const l of el.labels) parts.push(l.innerText);
    if (el.children.length === 0 || cmcp.interactive(el) || cmcp.role(el) !== 'generic') parts.push(cmcp.clean(el.innerText || el.textContent, 300));
    else for (const n of el.childNodes) if (n.nodeType === Node.TEXT_NODE) parts.push(n.textContent);
    return parts.filter(Boolean).join(' ').toLowerCase();
  };
  const matches = [];
  const all = document.body ? document.body.querySelectorAll('*') : [];
  for (const el of all) {
    if (['SCRIPT', 'STYLE', 'NOSCRIPT', 'TEMPLATE'].includes(el.tagName)) continue;
    const text = haystack(el);
    if (!words.every((w) => text.includes(w))) continue;
    if (cmcp.isHidden(el) || el.closest('[aria-hidden=true]')) continue;
    const r = el.getBoundingClientRect();
    if (r.width === 0 && r.height === 0) continue;
    matches.push(el);
  }
  const interactiveHits = matches.filter((el) => cmcp.interactive(el));
  const kept = matches.filter((el) => {
    if (interactiveHits.some((other) => other !== el && other.contains(el))) return false;
    if (cmcp.interactive(el)) return true;
    return !matches.some((other) => other !== el && el.contains(other));
  });
  kept.sort((a, b) => Number(cmcp.interactive(b)) - Number(cmcp.interactive(a)));
  return kept.slice(0, limit).map((el) => {
    const r = el.getBoundingClientRect();
    return cmcp.describe(el) + ' at (' + Math.round(r.left + r.width / 2) + ', ' + Math.round(r.top + r.height / 2) + ')';
  }).join('\n');
}
