(function () {
  // Sends console calls, uncaught errors and unhandled rejections to Ora's MCP console buffer.
  const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.oraMcpEvents;
  if (!handler) return;
  const LEVELS = { log: 'log', info: 'info', warn: 'warning', error: 'error', debug: 'debug', trace: 'trace', dir: 'dir', table: 'table' };

  // Renders one console argument as plain text.
  const show = (value) => {
    if (typeof value === 'string') return value;
    if (value instanceof Error) return String(value);
    if (typeof value === 'function') return 'function ' + (value.name || '(anonymous)');
    if (value === null || typeof value !== 'object') return String(value);
    if (typeof Node !== 'undefined' && value instanceof Node) return '<' + value.nodeName.toLowerCase() + '>';
    try {
      const text = JSON.stringify(value);
      return text === undefined ? Object.prototype.toString.call(value) : text;
    } catch (error) {
      return Object.prototype.toString.call(value);
    }
  };

  // Posts one console entry, cut to 10000 characters.
  const send = (level, text) => {
    const clipped = text.length > 10000 ? text.slice(0, 9999) + '…' : text;
    try { handler.postMessage({ type: 'console', level: level, text: clipped }); } catch (error) {}
  };

  for (const method of Object.keys(LEVELS)) {
    const original = console[method];
    if (typeof original !== 'function') continue;
    console[method] = function (...args) {
      send(LEVELS[method], args.map(show).join(' '));
      return original.apply(this, args);
    };
  }
  const originalAssert = console.assert;
  console.assert = function (condition, ...args) {
    if (!condition) send('assert', args.length ? args.map(show).join(' ') : 'console.assert');
    return originalAssert.apply(this, [condition, ...args]);
  };
  window.addEventListener('error', (event) => {
    const where = event.filename ? ' (' + event.filename + ':' + event.lineno + ':' + event.colno + ')' : '';
    const error = event.error !== undefined && event.error !== null ? show(event.error) : event.message;
    send('exception', 'Uncaught ' + error + where);
  });
  window.addEventListener('unhandledrejection', (event) => {
    send('exception', 'Uncaught (in promise) ' + show(event.reason));
  });
})();
