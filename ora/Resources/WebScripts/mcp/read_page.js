function (args, cmcp) {
  // Builds the accessibility-style tree, one line per node, indented by depth.
  const showHidden = args.filter === 'all';
  const onlyInteractive = args.filter === 'interactive';
  const maxDepth = Number(args.depth) || 15;
  const maxChars = Number(args.max_chars) || 50000;
  const root = args.ref_id ? cmcp.lookup(args.ref_id) : document.body || document.documentElement;
  const SKIP = new Set(['SCRIPT', 'STYLE', 'NOSCRIPT', 'TEMPLATE', 'META', 'LINK', 'HEAD']);
  const lines = [];
  let size = 0;
  let truncated = false;

  // Adds one indented line unless max_chars is reached.
  const push = (depth, line) => {
    if (truncated) return;
    const full = '  '.repeat(depth) + line;
    if (size + full.length + 1 > maxChars) { truncated = true; return; }
    lines.push(full);
    size += full.length + 1;
  };

  // Returns the text of the direct text children of an element.
  const ownText = (el) => {
    let t = '';
    for (const n of el.childNodes) if (n.nodeType === Node.TEXT_NODE) t += n.textContent;
    return cmcp.clean(t, 200);
  };

  // Visits an element and its children, printing meaningful nodes.
  const walk = (el, depth) => {
    if (truncated || SKIP.has(el.tagName)) return;
    if (!showHidden && cmcp.isHidden(el)) return;
    const role = cmcp.role(el);
    const name = cmcp.name(el);
    let childDepth = depth;
    if (onlyInteractive) {
      if (cmcp.interactive(el)) push(0, cmcp.describe(el));
    } else if (depth <= maxDepth) {
      const meaningful = role !== 'generic' || name || cmcp.interactive(el);
      if (meaningful) {
        push(depth, cmcp.describe(el));
        childDepth = depth + 1;
      }
      const t = ownText(el);
      if (t && !(meaningful && name && name.includes(t.slice(0, 50)))) push(childDepth, 'text "' + t.replace(/"/g, "'") + '"');
    } else {
      return;
    }
    for (const child of el.children) walk(child, childDepth);
    if (el.shadowRoot) for (const child of el.shadowRoot.children) walk(child, childDepth);
  };

  if (root) walk(root, 0);
  const head = 'Page: ' + cmcp.clean(document.title, 120) + ' — ' + location.href + '\nViewport: ' + innerWidth + 'x' + innerHeight + ', scroll ' + Math.round(scrollX) + ',' + Math.round(scrollY) + '\n';
  return head + lines.join('\n') + (truncated ? '\n[… truncated at ' + maxChars + ' characters; use ref_id or a smaller depth]' : '');
}
