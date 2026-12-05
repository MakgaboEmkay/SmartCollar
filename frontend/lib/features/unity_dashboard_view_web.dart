import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

const _viewType = 'smartcollar-unity-model';
const _modelUrl = '/unity/smartcollar/index.html';
const _frameId = 'smartcollar-unity-model-frame';

final StreamController<Map<String, dynamic>> _unityEvents =
    StreamController<Map<String, dynamic>>.broadcast();

web.HTMLIFrameElement? _modelFrame;
bool _viewFactoryRegistered = false;
bool _messageListenerRegistered = false;

Widget buildUnityDashboardView({
  required ValueChanged<String> onStatusChanged,
  required ValueChanged<String> onComponentSelected,
}) {
  return _UnityDashboardView(
    onStatusChanged: onStatusChanged,
    onComponentSelected: onComponentSelected,
  );
}

void sendUnityCommand(String command, Map<String, Object?> payload) {
  final frame = _modelFrame;
  final target = frame?.contentWindow;
  if (target == null) return;
  target.postMessage(
    jsonEncode({
      'version': 1,
      'type': 'command',
      'command': command,
      'payload': payload,
    }).toJS,
    web.window.location.origin.toJS,
  );
}

void _registerViewFactory() {
  if (_viewFactoryRegistered) return;

  ui.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
    final frame = web.HTMLIFrameElement()
      ..id = _frameId
      ..title = 'Interactive SmartCollar 3D model'
      ..src = _modelUrl
      ..allowFullscreen = true;
    frame.style
      ..border = '0'
      ..width = '100%'
      ..height = '100%'
      ..backgroundColor = '#111816';
    _modelFrame = frame;
    return frame;
  });
  _viewFactoryRegistered = true;
}

void _listenForUnityEvents() {
  if (_messageListenerRegistered) return;
  web.window.addEventListener('message', _handleWindowMessage.toJS);
  _messageListenerRegistered = true;
}

void _handleWindowMessage(web.Event event) {
  final messageEvent = event as web.MessageEvent;
  if (messageEvent.origin != web.window.location.origin ||
      messageEvent.source != _modelFrame?.contentWindow) {
    return;
  }

  final message = messageEvent.data?.dartify();
  if (message is! String) return;
  try {
    final decoded = jsonDecode(message);
    if (decoded is! Map<String, dynamic> || decoded['version'] != 1) return;
    final type = decoded['type'];
    if (type is! String ||
        !const {
          'ready',
          'error',
          'componentSelected',
          'selectionApplied',
          'telemetryApplied',
        }.contains(type)) {
      return;
    }

    if (type == 'ready') {
      sendUnityCommand('initialize', const {});
    }
    _unityEvents.add(decoded);
  } on FormatException {
    _unityEvents.add({
      'version': 1,
      'type': 'error',
      'message': 'Unity sent an invalid event.',
    });
  }
}

class _UnityDashboardView extends StatefulWidget {
  const _UnityDashboardView({
    required this.onStatusChanged,
    required this.onComponentSelected,
  });

  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onComponentSelected;

  @override
  State<_UnityDashboardView> createState() => _UnityDashboardViewState();
}

class _UnityDashboardViewState extends State<_UnityDashboardView> {
  StreamSubscription<Map<String, dynamic>>? _eventSubscription;
  bool? _buildAvailable;
  String? _availabilityMessage;

  @override
  void initState() {
    super.initState();
    _listenForUnityEvents();
    _eventSubscription = _unityEvents.stream.listen(_handleUnityEvent);
    _checkBuildAvailability();
  }

  @override
  void didUpdateWidget(covariant _UnityDashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onStatusChanged != widget.onStatusChanged ||
        oldWidget.onComponentSelected != widget.onComponentSelected) {
      _eventSubscription?.cancel();
      _eventSubscription = _unityEvents.stream.listen(_handleUnityEvent);
    }
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkBuildAvailability() async {
    try {
      final response = await web.window.fetch(_modelUrl.toJS).toDart;
      final body = await response.text().toDart;
      final available = response.status == 200 &&
          body.toDart.contains('createUnityInstance') &&
          !body.toDart.contains('{{{');
      if (!mounted) return;
      setState(() {
        _buildAvailable = available;
        if (!available) {
          _availabilityMessage =
              'Build the existing Unity scene for WebGL to show the 3D collar here.';
        }
      });
      widget.onStatusChanged(available ? 'loading' : 'unavailable');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _buildAvailable = false;
        _availabilityMessage =
            'The Unity WebGL export could not be checked: $error';
      });
      widget.onStatusChanged('unavailable');
    }
  }

  void _handleUnityEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    switch (event['type']) {
      case 'ready':
        widget.onStatusChanged('ready');
        break;
      case 'error':
        widget.onStatusChanged(
          optionalEventMessage(event) ?? 'The Unity model could not start.',
        );
        break;
      case 'componentSelected':
        final name = event['displayName'];
        if (name is String && name.isNotEmpty) {
          widget.onComponentSelected(name);
        }
        break;
      case 'selectionApplied':
      case 'telemetryApplied':
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_buildAvailable == null) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF80BFA0)),
      );
    }
    if (!_buildAvailable!) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.view_in_ar_outlined,
                color: Colors.white70,
                size: 44,
              ),
              const SizedBox(height: 14),
              const Text(
                'Unity WebGL model unavailable',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_availabilityMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _availabilityMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ],
          ),
        ),
      );
    }

    _registerViewFactory();
    return const HtmlElementView(viewType: _viewType);
  }
}

String? optionalEventMessage(Map<String, dynamic> event) {
  final message = event['message'];
  return message is String && message.isNotEmpty ? message : null;
}
