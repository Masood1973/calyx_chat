import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

bool get supportsBrowserMediaViews => true;

Future<({String name, Uint8List bytes})?> pickBrowserMediaFile({
  String accept = 'video/*',
}) async {
  final Completer<({String name, Uint8List bytes})?> completer =
      Completer<({String name, Uint8List bytes})?>();
  try {
    final JSObject doc = globalContext['document']! as JSObject;
    final JSObject body = doc['body']! as JSObject;
    final JSObject input = doc.callMethod<JSObject>(
      'createElement'.toJS,
      'input'.toJS,
    );
    input['type'] = 'file'.toJS;
    input['accept'] = accept.toJS;
    input['style'] = 'position:fixed;left:-9999px;top:-9999px;opacity:0;'.toJS;

    void cleanup() {
      try {
        body.callMethod<JSAny?>('removeChild'.toJS, input);
      } catch (_) {}
    }

    input.callMethod<JSAny?>(
      'addEventListener'.toJS,
      'change'.toJS,
      ((JSObject _) {
        Future<void>(() async {
          try {
            final JSObject? files = input['files'] as JSObject?;
            final int len = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
            if (files == null || len == 0) {
              cleanup();
              if (!completer.isCompleted) completer.complete(null);
              return;
            }
            final JSObject file =
                files.callMethod<JSObject>('item'.toJS, 0.toJS);
            final String name =
                (file['name'] as JSString?)?.toDart ?? 'video.mp4';
            final JSPromise<JSArrayBuffer> bufPromise =
                file.callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS);
            final JSArrayBuffer jsBuf = await bufPromise.toDart;
            final Uint8List bytes = jsBuf.toDart.asUint8List();
            cleanup();
            if (!completer.isCompleted) {
              completer.complete((name: name, bytes: bytes));
            }
          } catch (_) {
            cleanup();
            if (!completer.isCompleted) completer.complete(null);
          }
        });
      }).toJS,
    );

    input.callMethod<JSAny?>(
      'addEventListener'.toJS,
      'cancel'.toJS,
      ((JSObject _) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
      }).toJS,
    );

    body.callMethod<JSAny?>('appendChild'.toJS, input);
    input.callMethod<JSAny?>('click'.toJS);
  } catch (_) {
    if (!completer.isCompleted) completer.complete(null);
  }
  return completer.future;
}

final Map<String, JSObject> _registeredVideos = <String, JSObject>{};
final Set<String> _registeredViewIds = <String>{};

String _buildDownloadUrl(String url, {String? fileName}) {
  final Uri? uri = Uri.tryParse(url);
  if (uri == null) return url;
  if (!uri.path.contains('/api/uploads/')) return url;
  final Map<String, String> params = Map<String, String>.from(
    uri.queryParameters,
  );
  params['download'] = '1';
  if (fileName != null && fileName.trim().isNotEmpty) {
    params['name'] = fileName.trim();
  }
  return uri.replace(queryParameters: params).toString();
}

Future<bool> downloadFileUrl(String url, {String? fileName}) async {
  try {
    final JSObject doc = globalContext['document']! as JSObject;
    final JSObject body = doc['body']! as JSObject;
    final JSObject anchor = doc.callMethod<JSObject>(
      'createElement'.toJS,
      'a'.toJS,
    );
    final String dlUrl = _buildDownloadUrl(url, fileName: fileName);
    anchor['href'] = dlUrl.toJS;
    anchor['download'] = (fileName ?? 'download').toJS;
    anchor['target'] = '_blank'.toJS;
    anchor['rel'] = 'noopener'.toJS;
    body.callMethod<JSAny?>('appendChild'.toJS, anchor);
    anchor.callMethod<JSAny?>('click'.toJS);
    body.callMethod<JSAny?>('removeChild'.toJS, anchor);
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> openUrlInNewTab(String url) async {
  try {
    final JSObject win = globalContext['window']! as JSObject;
    win.callMethod<JSAny?>('open'.toJS, url.toJS, '_blank'.toJS);
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> requestVideoPictureInPicture(String viewId) async {
  final JSObject? video = _registeredVideos[viewId];
  if (video == null) return false;
  try {
    final JSPromise<JSAny?>? promise = video.callMethod<JSPromise<JSAny?>?>(
      'requestPictureInPicture'.toJS,
    );
    if (promise != null) {
      await promise.toDart;
    }
    return true;
  } catch (_) {
    return false;
  }
}

Widget buildWebVideoPlayer({required String url, required String viewId}) {
  if (!_registeredViewIds.contains(viewId)) {
    _registeredViewIds.add(viewId);
    ui_web.platformViewRegistry.registerViewFactory(viewId, (int _) {
      final JSObject doc = globalContext['document']! as JSObject;
      final JSObject video = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'video'.toJS,
      );
      video['src'] = url.toJS;
      video['controls'] = true.toJS;
      video['autoplay'] = true.toJS;
      video['playsInline'] = true.toJS;
      final JSObject style = video['style']! as JSObject;
      style['width'] = '100%'.toJS;
      style['height'] = '100%'.toJS;
      style['backgroundColor'] = '#000'.toJS;
      style['borderRadius'] = '12px'.toJS;
      style['objectFit'] = 'contain'.toJS;
      _registeredVideos[viewId] = video;
      return video;
    });
  }
  return HtmlElementView(viewType: viewId);
}

Widget buildWebDocFrame({required String url, required String viewId}) {
  if (!_registeredViewIds.contains(viewId)) {
    _registeredViewIds.add(viewId);
    ui_web.platformViewRegistry.registerViewFactory(viewId, (int _) {
      final JSObject doc = globalContext['document']! as JSObject;
      final JSObject iframe = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'iframe'.toJS,
      );
      iframe['src'] = url.toJS;
      final JSObject style = iframe['style']! as JSObject;
      style['width'] = '100%'.toJS;
      style['height'] = '100%'.toJS;
      style['border'] = 'none'.toJS;
      style['borderRadius'] = '12px'.toJS;
      style['backgroundColor'] = '#ffffff'.toJS;
      return iframe;
    });
  }
  return HtmlElementView(viewType: viewId);
}

final Map<String, void Function(String, Uint8List)> _pickerCallbacks =
    <String, void Function(String, Uint8List)>{};

Widget buildWebVideoFilePickerButton({
  required String viewId,
  required String label,
  required void Function(String name, Uint8List bytes) onPicked,
}) {
  _pickerCallbacks[viewId] = onPicked;
  if (!_registeredViewIds.contains(viewId)) {
    _registeredViewIds.add(viewId);
    ui_web.platformViewRegistry.registerViewFactory(viewId, (int _) {
      final JSObject doc = globalContext['document']! as JSObject;
      final JSObject wrapper = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'div'.toJS,
      );
      final JSObject wStyle = wrapper['style']! as JSObject;
      wStyle['position'] = 'relative'.toJS;
      wStyle['display'] = 'flex'.toJS;
      wStyle['alignItems'] = 'center'.toJS;
      wStyle['justifyContent'] = 'center'.toJS;
      wStyle['width'] = '100%'.toJS;
      wStyle['height'] = '100%'.toJS;
      wStyle['backgroundColor'] = '#16A34A'.toJS;
      wStyle['color'] = '#FFFFFF'.toJS;
      wStyle['fontFamily'] = 'sans-serif'.toJS;
      wStyle['fontWeight'] = '700'.toJS;
      wStyle['fontSize'] = '14px'.toJS;
      wStyle['borderRadius'] = '12px'.toJS;
      wStyle['overflow'] = 'hidden'.toJS;
      wStyle['cursor'] = 'pointer'.toJS;
      wStyle['userSelect'] = 'none'.toJS;

      final JSObject spanEl = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'span'.toJS,
      );
      spanEl['textContent'] = label.toJS;
      final JSObject sStyle = spanEl['style']! as JSObject;
      sStyle['pointerEvents'] = 'none'.toJS;
      wrapper.callMethod<JSAny?>('appendChild'.toJS, spanEl);

      final JSObject input = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'input'.toJS,
      );
      input['type'] = 'file'.toJS;
      input['accept'] = 'video/*'.toJS;
      final JSObject iStyle = input['style']! as JSObject;
      iStyle['position'] = 'absolute'.toJS;
      iStyle['top'] = '0'.toJS;
      iStyle['left'] = '0'.toJS;
      iStyle['width'] = '100%'.toJS;
      iStyle['height'] = '100%'.toJS;
      iStyle['opacity'] = '0'.toJS;
      iStyle['cursor'] = 'pointer'.toJS;
      iStyle['zIndex'] = '10'.toJS;

      input.callMethod<JSAny?>(
        'addEventListener'.toJS,
        'change'.toJS,
        ((JSObject _) {
          Future<void>(() async {
            try {
              final JSObject? files = input['files'] as JSObject?;
              final int len = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
              if (files == null || len == 0) return;
              final JSObject file =
                  files.callMethod<JSObject>('item'.toJS, 0.toJS);
              final String name =
                  (file['name'] as JSString?)?.toDart ?? 'video.mp4';
              final JSPromise<JSArrayBuffer> bufPromise =
                  file.callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS);
              final JSArrayBuffer jsBuf = await bufPromise.toDart;
              final Uint8List bytes = jsBuf.toDart.asUint8List();
              _pickerCallbacks[viewId]?.call(name, bytes);
            } catch (_) {}
          });
        }).toJS,
      );

      wrapper.callMethod<JSAny?>('appendChild'.toJS, input);
      return wrapper;
    });
  }
  return SizedBox(
    height: 48,
    width: double.infinity,
    child: HtmlElementView(viewType: viewId),
  );
}

Future<bool> triggerPwaInstallPrompt() async {
  try {
    final JSPromise<JSBoolean>? promise =
        globalContext.callMethod<JSPromise<JSBoolean>?>(
          '_triggerCalyxInstall'.toJS,
        );
    if (promise == null) return false;
    final JSBoolean res = await promise.toDart;
    return res.toDart;
  } catch (_) {
    return false;
  }
}
