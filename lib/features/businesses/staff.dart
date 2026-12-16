import 'package:material_ui/material_ui.dart' hide Ink;

import 'checkout.dart';
import '../../app/wallet_state.dart';
import '../../core/design.dart';
import '../../data/api_repository.dart';
import '../../domain/models.dart';
import '../auth/sign_in.dart';

class StaffPage extends StatefulWidget {
  const StaffPage(this.origin, {super.key});
  final Uri origin;
  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  late final _api = ApiRepository(widget.origin, staff: true);
  late final WalletState _state;
  @override
  void initState() {
    super.initState();
    _state = WalletState(_api);
    _state.initialize();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Кабинет бизнеса')),
    body: ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        if (_state.loading) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }
        if (_state.error case final error?) {
          return AppError(error, _state.initialize);
        }
        if (!_state.signedIn) return SignInPage(_state);
        final businesses = _state.data?.businesses ?? [];
        return ListView(
          padding: const EdgeInsets.all(Ink.inset),
          children: [
            if (businesses.isEmpty)
              const Surface(
                child: Text(
                  'У этого аккаунта нет организаций с доступом к кабинету.',
                ),
              ),
            for (final business in businesses)
              Surface(
                child: Column(
                  children: [
                    ListTile(
                      title: Text(business.name),
                      subtitle: Text(business.benefit),
                      trailing: business.staffRole == 'owner'
                          ? IconButton(
                              tooltip: 'Редактировать',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      _BusinessEditor(business, _state, _api),
                                ),
                              ),
                            )
                          : null,
                    ),
                    if (business.discount != null)
                      FilledButton.icon(
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Проверить скидку'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CheckoutPage(business, _api),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            TextButton(
              onPressed: () => runAction(context, _state.signOut),
              child: const Text('Выйти из кабинета'),
            ),
          ],
        );
      },
    ),
  );
}

class _BusinessEditor extends StatefulWidget {
  const _BusinessEditor(this.business, this.state, this.api);
  final Business business;
  final WalletState state;
  final ApiRepository api;
  @override
  State<_BusinessEditor> createState() => _BusinessEditorState();
}

class _BusinessEditorState extends State<_BusinessEditor> {
  final _form = GlobalKey<FormState>();
  late final _fields = <String, (String, TextEditingController)>{
    'name': ('Название', TextEditingController(text: widget.business.name)),
    'description': (
      'Описание',
      TextEditingController(text: widget.business.description),
    ),
    'address': ('Адрес', TextEditingController(text: widget.business.address)),
    'contact': (
      'Контактные данные',
      TextEditingController(text: widget.business.contact),
    ),
    'hours': (
      'Время работы',
      TextEditingController(text: widget.business.hours),
    ),
    'cover': (
      'HTTPS-ссылка на фото',
      TextEditingController(text: widget.business.cover),
    ),
    'discount': (
      'Постоянная скидка, %',
      TextEditingController(text: widget.business.discount?.toString()),
    ),
    'latitude': (
      'Широта',
      TextEditingController(text: widget.business.latitude?.toString()),
    ),
    'longitude': (
      'Долгота',
      TextEditingController(text: widget.business.longitude?.toString()),
    ),
  };
  bool _saving = false;

  @override
  void dispose() {
    for (final (_, controller) in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validate(String key, String raw) {
    final value = raw.trim();
    if (key == 'discount') {
      final percent = int.tryParse(value);
      return (widget.business.discount == null && value.isEmpty) ||
              (percent != null && percent >= 1 && percent <= 100)
          ? null
          : 'Введите число от 1 до 100.';
    }
    if (key == 'latitude' || key == 'longitude') {
      final coordinate = double.tryParse(value.replaceAll(',', '.'));
      return value.isEmpty ||
              (coordinate != null &&
                  coordinate.abs() <= (key == 'latitude' ? 90 : 180))
          ? null
          : 'Укажите координату в градусах.';
    }
    if (key == 'cover') {
      final uri = Uri.tryParse(value);
      return value.isEmpty || (uri?.scheme == 'https' && uri!.host.isNotEmpty)
          ? null
          : 'Укажите HTTPS-ссылку.';
    }
    return value.isEmpty ? 'Заполните поле.' : null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    await runAction(context, () async {
      final fields = <String, dynamic>{};
      for (final entry in _fields.entries) {
        final value = entry.value.$2.text.trim();
        fields[entry.key] = switch (entry.key) {
          'cover' => value.isEmpty ? null : value,
          'discount' => int.tryParse(value),
          'latitude' ||
          'longitude' => double.tryParse(value.replaceAll(',', '.')),
          _ => value,
        };
      }
      await widget.state.update(
        () => widget.api.editBusiness(widget.business.id, fields),
      );
      if (mounted) Navigator.pop(context);
    });
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.business.name)),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(Ink.inset),
        children: [
          for (final entry in _fields.entries)
            if (entry.key != 'discount' || widget.business.discount != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextFormField(
                  controller: entry.value.$2,
                  enabled: !_saving,
                  decoration: InputDecoration(labelText: entry.value.$1),
                  validator: (value) => _validate(entry.key, value ?? ''),
                ),
              ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Сохранить изменения'),
          ),
        ],
      ),
    ),
  );
}
