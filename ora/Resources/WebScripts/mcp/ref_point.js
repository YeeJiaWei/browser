function (args, cmcp) {
  // Scrolls the ref's element into view and returns the centre of its box in viewport CSS px.
  const el = cmcp.lookup(args.ref);
  el.scrollIntoView({ block: 'center', inline: 'center', behavior: 'instant' });
  const r = el.getBoundingClientRect();
  if (r.width === 0 && r.height === 0) throw new Error(args.ref + ' has no size on screen.');
  return { x: Math.round(r.left + r.width / 2), y: Math.round(r.top + r.height / 2) };
}
