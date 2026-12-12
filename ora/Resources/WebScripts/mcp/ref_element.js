function (args, cmcp) {
  // Returns the element of a ref (evaluated without returnByValue to get its objectId).
  return cmcp.lookup(args.ref);
}
