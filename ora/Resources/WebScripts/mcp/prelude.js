function () {
  // Per-document registry of element refs; survives until navigation.
  const state = window.__cmcp || (window.__cmcp = { refs: new Map(), next: 1, ids: new WeakMap() });
  if (!state.ids) state.ids = new WeakMap();

  const INPUT_ROLES = {
    button: 'button', submit: 'button', reset: 'button', image: 'button',
    checkbox: 'checkbox', radio: 'radio', range: 'slider', number: 'spinbutton',
    search: 'searchbox', email: 'textbox', tel: 'textbox', url: 'textbox', text: 'textbox',
    password: 'textbox', file: 'button', date: 'textbox', 'datetime-local': 'textbox',
    month: 'textbox', week: 'textbox', time: 'textbox', color: 'button'
  };
  const TAG_ROLES = {
    a: 'link', area: 'link', article: 'article', aside: 'complementary', button: 'button',
    datalist: 'listbox', details: 'group', dialog: 'dialog', fieldset: 'group', figure: 'figure',
    footer: 'contentinfo', form: 'form', h1: 'heading', h2: 'heading', h3: 'heading',
    h4: 'heading', h5: 'heading', h6: 'heading', header: 'banner', hr: 'separator',
    iframe: 'iframe', img: 'img', li: 'listitem', main: 'main', menu: 'list', meter: 'meter',
    nav: 'navigation', ol: 'list', optgroup: 'group', option: 'option', output: 'status',
    p: 'paragraph', progress: 'progressbar', section: 'region', summary: 'button', svg: 'img',
    table: 'table', tbody: 'rowgroup', td: 'cell', textarea: 'textbox', tfoot: 'rowgroup',
    th: 'columnheader', thead: 'rowgroup', tr: 'row', ul: 'list', video: 'video', audio: 'audio',
    label: 'label', select: 'combobox', canvas: 'canvas'
  };
  const INTERACTIVE_ROLES = new Set(['button', 'link', 'textbox', 'searchbox', 'checkbox', 'radio',
    'combobox', 'listbox', 'option', 'slider', 'spinbutton', 'switch', 'tab', 'menuitem',
    'menuitemcheckbox', 'menuitemradio', 'treeitem']);

  // Collapses whitespace and cuts text to max characters.
  const clean = (s, max) => {
    const t = String(s == null ? '' : s).replace(/\s+/g, ' ').trim();
    return max && t.length > max ? t.slice(0, max - 1) + '…' : t;
  };

  // Returns the ref of an element, issuing a new one if needed.
  const register = (el) => {
    let ref = state.ids.get(el);
    if (ref && state.refs.has(ref) && state.refs.get(ref).deref() === el) return ref;
    ref = 'ref_' + state.next++;
    state.refs.set(ref, new WeakRef(el));
    state.ids.set(el, ref);
    return ref;
  };

  // Returns the live element of a ref, or throws.
  const lookup = (ref) => {
    const weak = state.refs.get(String(ref));
    const el = weak && weak.deref();
    if (!el || !el.isConnected) {
      throw new Error(ref + ' was not found on this page. Call read_page or find again.');
    }
    return el;
  };

  // Tells whether an element is hidden from the user.
  const isHidden = (el) => {
    if (el.hidden || el.getAttribute('aria-hidden') === 'true') return true;
    const style = getComputedStyle(el);
    if (style.display === 'none' || style.visibility === 'hidden') return true;
    return el.tagName === 'INPUT' && el.type === 'hidden';
  };

  // Returns the ARIA role, else the implicit role of the tag.
  const role = (el) => {
    const explicit = el.getAttribute('role');
    if (explicit) return explicit.split(/\s+/)[0];
    const tag = el.tagName.toLowerCase();
    if (tag === 'input') return INPUT_ROLES[(el.type || 'text').toLowerCase()] || 'textbox';
    if (tag === 'a' || tag === 'area') return el.hasAttribute('href') ? 'link' : 'generic';
    if (tag === 'select') return el.multiple || el.size > 1 ? 'listbox' : 'combobox';
    if (tag === 'section') return el.hasAttribute('aria-label') || el.hasAttribute('aria-labelledby') ? 'region' : 'generic';
    if (el.isContentEditable && el.getAttribute('contenteditable') !== null) return 'textbox';
    return TAG_ROLES[tag] || 'generic';
  };

  // Returns the text of the labels bound to a form control.
  const labelText = (el) => {
    if (el.labels && el.labels.length) return Array.from(el.labels).map((l) => l.innerText).join(' ');
    return '';
  };

  // Returns the accessible name of an element.
  const name = (el) => {
    const r = role(el);
    const aria = el.getAttribute('aria-label');
    if (aria) return clean(aria, 100);
    const by = el.getAttribute('aria-labelledby');
    if (by) {
      const t = by.split(/\s+/).map((id) => document.getElementById(id)).filter(Boolean).map((n) => n.innerText || n.textContent).join(' ');
      if (clean(t)) return clean(t, 100);
    }
    const tag = el.tagName.toLowerCase();
    if (tag === 'img' || tag === 'area' || (tag === 'input' && el.type === 'image')) return clean(el.getAttribute('alt'), 100);
    if (['input', 'select', 'textarea'].includes(tag)) {
      if (tag === 'input' && ['button', 'submit', 'reset'].includes(el.type)) return clean(el.value, 100);
      return clean(labelText(el) || el.getAttribute('title') || el.getAttribute('placeholder'), 100);
    }
    if (['button', 'link', 'heading', 'option', 'tab', 'menuitem', 'cell', 'columnheader', 'label', 'listitem', 'treeitem', 'switch', 'checkbox', 'radio'].includes(r) || tag === 'summary') {
      return clean(el.innerText || el.textContent, 100);
    }
    if (tag === 'svg') {
      const title = el.querySelector('title');
      if (title) return clean(title.textContent, 100);
    }
    return clean(el.getAttribute('title'), 100);
  };

  // Tells whether the user can act on an element.
  const interactive = (el) => {
    const r = role(el);
    if (INTERACTIVE_ROLES.has(r)) return true;
    if (el.tagName === 'SUMMARY' || el.isContentEditable) return true;
    if (el.hasAttribute('onclick')) return true;
    const tabindex = el.getAttribute('tabindex');
    return tabindex !== null && Number(tabindex) >= 0;
  };

  // Returns the extra fields of a line: href, value, checked, disabled, placeholder.
  const extras = (el) => {
    const out = [];
    const tag = el.tagName.toLowerCase();
    if (tag === 'a' && el.getAttribute('href')) out.push('href="' + clean(el.getAttribute('href'), 200) + '"');
    if (tag === 'input' && (el.type === 'checkbox' || el.type === 'radio')) {
      out.push('checked=' + el.checked);
    } else if (tag === 'input' && el.type === 'file') {
      out.push('type="file" files=' + el.files.length);
    } else if (['input', 'textarea', 'select'].includes(tag) && el.type !== 'password' && el.value) {
      out.push('value="' + clean(el.value, 100) + '"');
    }
    const checked = el.getAttribute('aria-checked');
    if (checked !== null) out.push('checked=' + checked);
    if (el.disabled || el.getAttribute('aria-disabled') === 'true') out.push('disabled');
    const ph = el.getAttribute('placeholder');
    if (ph) out.push('placeholder="' + clean(ph, 100) + '"');
    if (role(el) === 'heading') out.push('level=' + (el.getAttribute('aria-level') || el.tagName.slice(1)));
    return out.join(' ');
  };

  // Formats one element line: role "name" [ref] extras.
  const describe = (el) => {
    const n = name(el);
    const x = extras(el);
    return role(el) + (n ? ' "' + n.replace(/"/g, "'") + '"' : '') + ' [' + register(el) + ']' + (x ? ' ' + x : '');
  };

  return { state, clean, register, lookup, isHidden, role, name, interactive, extras, describe };
}
