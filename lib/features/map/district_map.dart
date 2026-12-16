import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart' hide Ink;
import 'package:url_launcher/url_launcher.dart';

import '../../app/wallet_state.dart';
import '../../core/design.dart';
import '../../domain/models.dart';
import '../../domain/repository.dart';
import '../businesses/catalog.dart';
import 'yandex_map_native.dart'
    if (dart.library.js_interop) 'yandex_map_web.dart';

class DistrictMap extends StatefulWidget {
  const DistrictMap(this.state, {required this.active, super.key});
  final WalletState state;
  final bool active;

  @override
  State<DistrictMap> createState() => _DistrictMapState();
}

class _DistrictMapState extends State<DistrictMap> {
  bool _useYandex = yandexMapSupported;

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    final items = widget.state.data!.businesses
        .where((b) => b.latitude != null && b.longitude != null)
        .toList();
    final markers = [
      for (final business in items)
        '${business.longitude},${business.latitude}',
    ];
    final yandex = Uri.https('yandex.ru', '/map-widget/v1/', {
      'll': '37.8559,55.6833',
      'z': '14',
      if (markers.isNotEmpty) 'pt': markers.join('~'),
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(Ink.inset),
          child: Heading('Карта района'),
        ),
        if (yandexMapSupported)
          Padding(
            padding: const EdgeInsets.fromLTRB(Ink.inset, 0, Ink.inset, 12),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Яндекс Карты')),
                ButtonSegment(value: false, label: Text('OpenStreetMap')),
              ],
              selected: {_useYandex},
              onSelectionChanged: (choice) =>
                  setState(() => _useYandex = choice.single),
            ),
          ),
        Expanded(
          child: _useYandex
              ? EmbeddedYandexMap(yandex, key: ValueKey(yandex))
              : FlutterMap(
                  options: const MapOptions(
                    initialCenter: LatLng(55.6833, 37.8559),
                    initialZoom: 14,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: const String.fromEnvironment(
                        'MAP_TILES',
                        defaultValue:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      ),
                      userAgentPackageName: 'ru.julebino.julebino_wallet',
                      maxNativeZoom: 19,
                    ),
                    MarkerLayer(
                      markers: [
                        for (final business in items)
                          Marker(
                            point: LatLng(
                              business.latitude!,
                              business.longitude!,
                            ),
                            width: 48,
                            height: 48,
                            child: IconButton.filled(
                              tooltip: business.name,
                              onPressed: () => _details(context, business),
                              icon: const Icon(Icons.place),
                            ),
                          ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Material(
                        child: TextButton(
                          onPressed: () => launchUrl(
                            Uri.https('www.openstreetmap.org', '/copyright'),
                          ),
                          child: const Text('© OpenStreetMap contributors'),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        if (_useYandex && items.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: Ink.inset,
              vertical: 8,
            ),
            child: Row(
              children: [
                for (final business in items)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(business.name),
                      onPressed: () => _details(context, business),
                    ),
                  ),
              ],
            ),
          ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text(
              'Организации появятся здесь, когда владельцы укажут координаты.',
            ),
          ),
      ],
    );
  }

  void _details(BuildContext context, Business business) {
    final state = widget.state;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Ink.inset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading(business.name, subtitle: business.address),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BusinessPage(business, state),
                    ),
                  );
                },
                child: const Text('Об организации'),
              ),

              FilledButton(
                onPressed: () => runAction(sheet, () async {
                  final url = Uri.https('yandex.ru', '/maps/', {
                    'rtext': '~${business.latitude},${business.longitude}',
                    'rtt': 'auto',
                    'mode': 'routes',
                  });
                  if (!await launchUrl(
                    url,
                    mode: LaunchMode.externalApplication,
                  )) {
                    throw const WalletException(
                      'Не удалось открыть Яндекс Карты.',
                    );
                  }
                }),
                child: const Text('Маршрут в Яндекс Картах'),
              ),
              if (state.repository.demo) const Text('Метка демонстрационная.'),
            ],
          ),
        ),
      ),
    );
  }
}
