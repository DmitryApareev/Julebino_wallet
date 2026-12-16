import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

bool get yandexMapSupported => true;

class EmbeddedYandexMap extends StatelessWidget {
  const EmbeddedYandexMap(this.uri, {super.key});
  final Uri uri;

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as web.HTMLIFrameElement;
      frame
        ..title = 'Яндекс Карта района Жулебино'
        ..src = uri.toString();
      frame.style
        ..width = '100%'
        ..height = '100%'
        ..border = '0';
    },
  );
}
