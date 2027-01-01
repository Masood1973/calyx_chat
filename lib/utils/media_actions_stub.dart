import 'dart:typed_data';

import 'package:flutter/material.dart';

bool get supportsBrowserMediaViews => false;

Future<({String name, Uint8List bytes})?> pickBrowserMediaFile({
  String accept = 'video/*',
}) async {
  return null;
}

Future<bool> triggerPwaInstallPrompt() async {
  return false;
}

Future<bool> downloadFileUrl(String url, {String? fileName}) async {
  return false;
}

Future<bool> openUrlInNewTab(String url) async {
  return false;
}

Future<bool> requestVideoPictureInPicture(String viewId) async {
  return false;
}

Widget buildWebVideoPlayer({required String url, required String viewId}) {
  return Container(
    color: Colors.black,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(24),
    child: const Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.videocam_rounded, color: Colors.white70, size: 48),
        SizedBox(height: 12),
        Text(
          'Use Download or Open Externally to play this video clip.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 13.5),
        ),
      ],
    ),
  );
}

Widget buildWebDocFrame({required String url, required String viewId}) {
  return const Center(child: Text('Use Download to open this document.'));
}

Widget buildWebVideoFilePickerButton({
  required String viewId,
  required String label,
  required void Function(String name, Uint8List bytes) onPicked,
}) {
  return const SizedBox.shrink();
}
