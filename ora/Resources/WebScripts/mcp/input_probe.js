function (args, cmcp) {
  // Records the input events the page receives, so Ora can tell whether a native event arrived.
  const probe = window.__oraMcpProbe || (window.__oraMcpProbe = { events: [], installed: false });
  if (!probe.installed) {
    const types = ['mousemove', 'mousedown', 'mouseup', 'click', 'keydown', 'keyup', 'input', 'wheel', 'scroll'];
    for (const type of types) {
      window.addEventListener(type, (event) => {
        probe.events.push({ type: event.type, trusted: event.isTrusted });
        if (probe.events.length > 300) probe.events.shift();
      }, { capture: true, passive: true });
    }
    probe.installed = true;
  }
  if (args.reset) probe.events = [];
  const hits = probe.events.filter((event) => event.type === args.type);
  const active = document.activeElement;
  const editable = !!active && (active.isContentEditable || active.tagName === 'TEXTAREA' || active.tagName === 'IFRAME' ||
    (active.tagName === 'INPUT' && !['checkbox', 'radio', 'button', 'submit', 'reset', 'file', 'image', 'range', 'color'].includes(active.type)));
  return { count: hits.length, trusted: hits.length ? hits[hits.length - 1].trusted : null, editable: editable };
}
