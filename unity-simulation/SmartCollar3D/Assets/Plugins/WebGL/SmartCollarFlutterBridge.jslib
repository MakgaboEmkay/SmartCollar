mergeInto(LibraryManager.library, {
  SmartCollarPostMessage: function (messagePointer) {
    var message = UTF8ToString(messagePointer);
    window.parent.postMessage(message, window.location.origin);
  }
});
