function (args, cmcp) {
  // Dispatches script events for an action that a native event could not deliver.
  const mods = { altKey: !!args.alt, ctrlKey: !!args.ctrl, metaKey: !!args.meta, shiftKey: !!args.shift };
  if (args.mode === 'text') {
    document.execCommand('insertText', false, args.text);
    return 'text';
  }
  if (args.mode === 'key') {
    const target = document.activeElement || document.body;
    const init = Object.assign({ key: args.key, code: args.code, keyCode: args.keyCode, which: args.keyCode,
      bubbles: true, cancelable: true, composed: true }, mods);
    const allowed = target.dispatchEvent(new KeyboardEvent('keydown', init));
    if (allowed && args.text) {
      target.dispatchEvent(new KeyboardEvent('keypress', init));
      document.execCommand('insertText', false, args.text === '\r' ? '\n' : args.text);
    }
    target.dispatchEvent(new KeyboardEvent('keyup', init));
    return 'key';
  }
  // Returns the element under a viewport point.
  const at = (x, y) => document.elementFromPoint(x, y) || document.body;
  if (args.mode === 'scroll') {
    // Tells whether an element scrolls its own content.
    const scrolls = (node) => {
      const style = getComputedStyle(node);
      return /(auto|scroll)/.test(style.overflowY + style.overflowX) &&
        (node.scrollHeight > node.clientHeight || node.scrollWidth > node.clientWidth);
    };
    let node = at(args.x, args.y);
    while (node && node !== document.body && node !== document.documentElement && !scrolls(node)) node = node.parentElement;
    const target = node && node !== document.body && node !== document.documentElement ? node : window;
    target.scrollBy({ left: args.dx, top: args.dy, behavior: 'instant' });
    return 'scroll';
  }
  // Fires one pointer or mouse event at an element.
  const fire = (el, Type, type, x, y, extra) => el.dispatchEvent(new Type(type, Object.assign({
    bubbles: true, cancelable: true, composed: true, view: window, clientX: x, clientY: y, button: args.button || 0
  }, mods, extra)));
  const el = at(args.x, args.y);
  if (args.kind === 'move') {
    fire(el, PointerEvent, 'pointerover', args.x, args.y);
    fire(el, MouseEvent, 'mouseover', args.x, args.y);
    fire(el, MouseEvent, 'mouseenter', args.x, args.y, { bubbles: false });
    fire(el, PointerEvent, 'pointermove', args.x, args.y);
    fire(el, MouseEvent, 'mousemove', args.x, args.y);
    return 'move';
  }
  if (args.kind === 'drag_move') {
    const end = at(args.x2, args.y2);
    fire(el, PointerEvent, 'pointermove', args.x, args.y, { buttons: 1 });
    fire(el, MouseEvent, 'mousemove', args.x, args.y, { buttons: 1 });
    fire(end, PointerEvent, 'pointermove', args.x2, args.y2, { buttons: 1 });
    fire(end, MouseEvent, 'mousemove', args.x2, args.y2, { buttons: 1 });
    return 'drag_move';
  }
  if (args.kind === 'drag') {
    const end = at(args.x2, args.y2);
    fire(el, PointerEvent, 'pointerdown', args.x, args.y, { buttons: 1 });
    fire(el, MouseEvent, 'mousedown', args.x, args.y, { buttons: 1, detail: 1 });
    fire(end, PointerEvent, 'pointermove', args.x2, args.y2, { buttons: 1 });
    fire(end, MouseEvent, 'mousemove', args.x2, args.y2, { buttons: 1 });
    fire(end, PointerEvent, 'pointerup', args.x2, args.y2);
    fire(end, MouseEvent, 'mouseup', args.x2, args.y2, { detail: 1 });
    return 'drag';
  }
  const buttons = args.button === 2 ? 2 : 1;
  for (let i = 1; i <= args.count; i++) {
    fire(el, PointerEvent, 'pointerdown', args.x, args.y, { buttons: buttons });
    fire(el, MouseEvent, 'mousedown', args.x, args.y, { buttons: buttons, detail: i });
    if (i === 1 && typeof el.focus === 'function') el.focus();
    fire(el, PointerEvent, 'pointerup', args.x, args.y);
    fire(el, MouseEvent, 'mouseup', args.x, args.y, { detail: i });
    fire(el, MouseEvent, args.button === 2 ? 'contextmenu' : 'click', args.x, args.y, { detail: i });
    if (i === 2 && args.button !== 2) fire(el, MouseEvent, 'dblclick', args.x, args.y, { detail: 2 });
  }
  return 'click';
}
