function (args, cmcp) {
  // Puts files sent as base64 into a file input by ref, then fires input and change.
  const el = cmcp.lookup(args.ref);
  if (el.tagName !== 'INPUT' || el.type !== 'file') {
    throw new Error(args.ref + ' is a <' + el.tagName.toLowerCase() + '>, not a file input.');
  }
  // Decodes base64 into bytes.
  const decode = (data) => {
    const binary = atob(data);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    return bytes;
  };
  const transfer = new DataTransfer();
  for (const file of args.files) {
    transfer.items.add(new File([decode(file.data)], file.name, { type: file.type, lastModified: file.lastModified }));
  }
  el.files = transfer.files;
  el.dispatchEvent(new Event('input', { bubbles: true }));
  el.dispatchEvent(new Event('change', { bubbles: true }));
  return 'Set ' + args.files.length + ' file(s) on ' + args.ref + '.';
}
