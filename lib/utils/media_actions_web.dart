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
      final JSObject labelEl = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'label'.toJS,
      );
      final JSObject lStyle = labelEl['style']! as JSObject;
      lStyle['display'] = 'flex'.toJS;
      lStyle['alignItems'] = 'center'.toJS;
      lStyle['justifyContent'] = 'center'.toJS;
      lStyle['width'] = '100%'.toJS;
      lStyle['height'] = '100%'.toJS;
      lStyle['backgroundColor'] = '#16A34A'.toJS;
      lStyle['color'] = '#FFFFFF'.toJS;
      lStyle['fontFamily'] = 'sans-serif'.toJS;
      lStyle['fontWeight'] = '700'.toJS;
      lStyle['fontSize'] = '14px'.toJS;
      lStyle['borderRadius'] = '12px'.toJS;
      lStyle['cursor'] = 'pointer'.toJS;
      lStyle['userSelect'] = 'none'.toJS;

      final JSObject spanEl = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'span'.toJS,
      );
      spanEl['textContent'] = label.toJS;
      labelEl.callMethod<JSAny?>('appendChild'.toJS, spanEl);

      final JSObject input = doc.callMethod<JSObject>(
        'createElement'.toJS,
        'input'.toJS,
      );
      input['type'] = 'file'.toJS;
      input['accept'] = 'video/*'.toJS;
      final JSObject iStyle = input['style']! as JSObject;
      iStyle['display'] = 'none'.toJS;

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

      labelEl.callMethod<JSAny?>('appendChild'.toJS, input);
      return labelEl;
    });
  }
  return SizedBox(
    height: 46,
    width: double.infinity,
    child: HtmlElementView(viewType: viewId),
  );
}
