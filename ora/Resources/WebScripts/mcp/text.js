function (args, cmcp) {
  // Returns the main text: article or main if present, else body.
  const root = document.querySelector('article') || document.querySelector('main, [role=main]') || document.body;
  if (!root) return '';
  const raw = (root.innerText || root.textContent || '').replace(/[ \t]+\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim();
  const max = Math.max(100, Number(args.max_chars) || 50000);
  const head = 'Title: ' + cmcp.clean(document.title) + '\nURL: ' + location.href + '\n\n';
  return raw.length > max ? head + raw.slice(0, max) + '\n[… truncated at ' + max + ' characters]' : head + raw;
}
