import 'package:material_ui/material_ui.dart' hide Ink;
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/wallet_state.dart';
import '../../data/api_repository.dart';
import '../../domain/models.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage(this.business, this.api, {super.key});
  final Business business;
  final ApiRepository api;
  @override
  State<CheckoutPage> createState() => _CheckoutState();
}

class _CheckoutState extends State<CheckoutPage> {
  bool _scanning = true;
  String? _error;
  int? _discount;

  Future<void> _scan(BarcodeCapture capture) async {
    if (!_scanning || ModalRoute.of(context)?.isCurrent != true) return;
    final value = capture.barcodes.firstOrNull?.rawValue;
    if (value == null) return;
    setState(() => _scanning = false);
    try {
      final result = await widget.api.checkDiscount(widget.business.id, value);
      if (mounted) setState(() => _discount = result);
    } catch (e) {
      if (mounted) setState(() => _error = WalletState.message(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.business.name)),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              if (_scanning) ...[
                const Text('Наведите камеру на QR-код клиента'),
                const SizedBox(height: 20),
                AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: MobileScanner(
                      onDetect: _scan,
                      errorBuilder: (_, _) => const Center(
                        child: Text(
                          'Камера недоступна. Проверьте разрешение в настройках устройства.',
                        ),
                      ),
                    ),
                  ),
                ),
              ] else if (_error == null && _discount == null)
                const CircularProgressIndicator.adaptive()
              else ...[
                Icon(
                  _discount == null
                      ? Icons.error_outline
                      : Icons.check_circle_outline,
                  size: 64,
                ),
                const SizedBox(height: 20),
                Text(
                  _error ?? 'Скидка $_discount%',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (_discount != null)
                  const Text('Примените скидку в кассовой системе'),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => setState(() {
                    _error = null;
                    _discount = null;
                    _scanning = true;
                  }),
                  child: const Text('Сканировать ещё'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
