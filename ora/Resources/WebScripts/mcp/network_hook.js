(function () {
  // Sends fetch, XHR and resource loads to Ora's MCP network buffer.
  const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.oraMcpEvents;
  if (!handler) return;
  const KINDS = {
    script: 'Script', css: 'Stylesheet', link: 'Stylesheet', img: 'Image', image: 'Image', video: 'Media',
    audio: 'Media', iframe: 'Document', frame: 'Document', navigation: 'Document', beacon: 'Ping', other: 'Other'
  };
  let next = 1;

  // Posts one network message.
  const post = (message) => {
    try { handler.postMessage(message); } catch (error) {}
  };

  // Resolves a URL against the page.
  const absolute = (url) => {
    try { return new URL(String(url), location.href).href; } catch (error) { return String(url); }
  };

  const originalFetch = window.fetch;
  if (typeof originalFetch === 'function') {
    window.fetch = function (input, init) {
      const id = 'r' + next++;
      const request = typeof Request !== 'undefined' && input instanceof Request ? input : null;
      const method = String((init && init.method) || (request && request.method) || 'GET').toUpperCase();
      post({ type: 'request', id: id, method: method, url: absolute(request ? request.url : input), kind: 'Fetch' });
      return originalFetch.apply(this, arguments).then((response) => {
        post({ type: 'response', id: id, status: response.status });
        return response;
      }, (error) => {
        post({ type: 'failed', id: id, error: String((error && error.message) || error) });
        throw error;
      });
    };
  }

  const XHR = window.XMLHttpRequest;
  if (XHR) {
    const open = XHR.prototype.open;
    const send = XHR.prototype.send;
    const requests = new WeakMap();
    XHR.prototype.open = function (method, url) {
      requests.set(this, { method: String(method).toUpperCase(), url: absolute(url) });
      return open.apply(this, arguments);
    };
    XHR.prototype.send = function () {
      const meta = requests.get(this);
      if (meta) {
        const id = 'r' + next++;
        let failure = 'failed';
        post({ type: 'request', id: id, method: meta.method, url: meta.url, kind: 'XHR' });
        this.addEventListener('abort', () => { failure = 'aborted'; });
        this.addEventListener('timeout', () => { failure = 'timed out'; });
        this.addEventListener('loadend', () => {
          post(this.status ? { type: 'response', id: id, status: this.status } : { type: 'failed', id: id, error: failure });
        });
      }
      return send.apply(this, arguments);
    };
  }

  // Posts a finished resource or document load seen by the Performance API.
  const record = (entry) => {
    if (entry.initiatorType === 'fetch' || entry.initiatorType === 'xmlhttprequest') return;
    const kind = entry.entryType === 'navigation' ? 'Document' : KINDS[entry.initiatorType] || 'Other';
    post({ type: 'resource', method: 'GET', url: entry.name, kind: kind, status: entry.responseStatus || 0 });
  };
  for (const type of ['navigation', 'resource']) {
    try {
      new PerformanceObserver((list) => list.getEntries().forEach(record)).observe({ type: type, buffered: true });
    } catch (error) {}
  }
})();
