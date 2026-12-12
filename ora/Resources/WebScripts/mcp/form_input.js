function (args, cmcp) {
  // Sets an input, textarea, select, checkbox, radio or contenteditable and fires input + change.
  const el = cmcp.lookup(args.ref);
  const value = args.value;
  const tag = el.tagName.toLowerCase();
  // Fires bubbling input and change events.
  const fire = () => {
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
  };
  // Tells whether a value means checked.
  const truthy = (v) => v === true || ['true', '1', 'on', 'yes', 'checked'].includes(String(v).toLowerCase());
  // Sets value through the native setter so frameworks see the change.
  const setNative = (proto, v) => {
    const setter = Object.getOwnPropertyDescriptor(proto, 'value').set;
    setter.call(el, v);
  };
  el.focus && el.focus();
  if (tag === 'input' && (el.type === 'checkbox' || el.type === 'radio')) {
    const want = truthy(value);
    if (el.checked !== want) el.click();
    if (el.checked !== want) { el.checked = want; fire(); }
    return 'Set ' + args.ref + ' checked=' + el.checked + '.';
  }
  if (tag === 'select') {
    const wanted = Array.isArray(value) ? value.map(String) : [String(value)];
    let found = 0;
    for (const opt of el.options) {
      const hit = wanted.includes(opt.value) || wanted.includes(opt.text.trim());
      if (el.multiple) { opt.selected = hit; } else if (hit && !found) { el.value = opt.value; }
      if (hit) found++;
    }
    if (!found) {
      const options = Array.from(el.options).map((o) => o.text.trim()).slice(0, 30).join(', ');
      throw new Error('No option of ' + args.ref + ' matches "' + wanted.join(', ') + '". Options: ' + options);
    }
    fire();
    return 'Set ' + args.ref + ' to "' + wanted.join(', ') + '".';
  }
  if (tag === 'input') {
    setNative(HTMLInputElement.prototype, String(value));
    fire();
    return 'Set ' + args.ref + ' to "' + el.value + '".';
  }
  if (tag === 'textarea') {
    setNative(HTMLTextAreaElement.prototype, String(value));
    fire();
    return 'Set ' + args.ref + ' (' + el.value.length + ' characters).';
  }
  if (el.isContentEditable) {
    el.textContent = String(value);
    el.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: String(value) }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
    return 'Set ' + args.ref + ' text.';
  }
  throw new Error(args.ref + ' is a <' + tag + '>, not a form control.');
}
