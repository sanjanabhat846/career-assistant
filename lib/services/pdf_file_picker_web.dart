import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// Web implementation keeping `<input type="file">` attached in the DOM until
/// the file bytes finish reading or cancellation is confirmed.
Future<({String name, Uint8List? bytes})?> pickPdfFileImpl() async {
  final completer = Completer<({String name, Uint8List? bytes})?>();

  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.pdf,application/pdf'
    ..style.position = 'fixed'
    ..style.left = '-9999px'
    ..style.top = '-9999px'
    ..style.width = '1px'
    ..style.height = '1px'
    ..style.opacity = '0';

  late final JSFunction onChangeJs;
  late final JSFunction onCancelJs;
  late final JSFunction onFocusJs;
  bool finished = false;

  void cleanup() {
    input.removeEventListener('change', onChangeJs);
    input.removeEventListener('cancel', onCancelJs);
    web.window.removeEventListener('focus', onFocusJs);
    input.remove();
  }

  Future<void> handleSelected(web.Event _) async {
    if (finished) return;
    final files = input.files;
    if (files == null || files.length == 0) {
      finished = true;
      cleanup();
      if (!completer.isCompleted) completer.complete(null);
      return;
    }

    final file = files.item(0);
    if (file == null) {
      finished = true;
      cleanup();
      if (!completer.isCompleted) completer.complete(null);
      return;
    }

    finished = true;
    try {
      final buffer = await file.arrayBuffer().toDart;
      final bytes = buffer.toDart.asUint8List();
      if (!completer.isCompleted) {
        completer.complete((name: file.name, bytes: bytes));
      }
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('Could not read "${file.name}" in browser: $e'),
        );
      }
    } finally {
      cleanup();
    }
  }

  void handleCancel(web.Event _) {
    if (finished) return;
    finished = true;
    cleanup();
    if (!completer.isCompleted) completer.complete(null);
  }

  void handleWindowFocus(web.Event _) {
    Future<void>.delayed(const Duration(milliseconds: 2500), () {
      if (finished) return;
      final count = input.files?.length ?? 0;
      if (count == 0) {
        finished = true;
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
      }
    });
  }

  onChangeJs = ((web.Event event) {
    handleSelected(event);
  }).toJS;
  onCancelJs = handleCancel.toJS;
  onFocusJs = handleWindowFocus.toJS;

  input.addEventListener('change', onChangeJs);
  input.addEventListener('cancel', onCancelJs);
  web.window.addEventListener('focus', onFocusJs);

  web.document.body?.append(input);
  input.click();

  return completer.future;
}
