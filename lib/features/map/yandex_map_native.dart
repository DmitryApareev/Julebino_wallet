import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

bool get yandexMapSupported =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;

class EmbeddedYandexMap extends StatefulWidget {
  const EmbeddedYandexMap(this.uri, {super.key});
  final Uri uri;
  @override
  State<EmbeddedYandexMap> createState() => _EmbeddedYandexMapState();
}

class _EmbeddedYandexMapState extends State<EmbeddedYandexMap> {
  late final WebViewController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (!request.isMainFrame) return NavigationDecision.navigate;
            final url = Uri.tryParse(request.url);
            return url?.scheme == 'https' &&
                    url?.host == 'yandex.ru' &&
                    url?.path == '/map-widget/v1/'
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() => _failed = true);
            }
          },
        ),
      )
      ..loadRequest(widget.uri);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Center(
        child: TextButton(
          onPressed: () {
            setState(() => _failed = false);
            _controller.loadRequest(widget.uri);
          },
          child: const Text('Повторить загрузку Яндекс Карты'),
        ),
      );
    }
    return WebViewWidget(controller: _controller);
  }
}
