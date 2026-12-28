import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

bool get supportsBrowserMediaViews => true;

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
