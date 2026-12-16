import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageRoute;
import 'package:material_ui/material_ui.dart' hide Ink;

import '../../app/wallet_state.dart';
import '../../core/design.dart';
import '../../domain/models.dart';
import '../businesses/catalog.dart';
import '../wallet/wallet.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage(
    this.state, {
    super.key,
    this.demoExit,
    required this.themeMode,
    required this.onThemeChanged,
    this.openBusiness,
  });
  final WalletState state;
  final VoidCallback? demoExit, openBusiness;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  @override
  Widget build(BuildContext context) {
    final profile = state.data!.profile;
    return ListView(
      padding: const EdgeInsets.all(Ink.inset),
      children: [
        const Wordmark(),
        const SizedBox(height: 24),
        const Heading('Профиль'),
        const SizedBox(height: 20),
        Surface(
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Ink.lime,
                foregroundImage: profile.photo.isEmpty
                    ? null
                    : NetworkImage(profile.photo),
                onForegroundImageError: profile.photo.isEmpty
                    ? null
                    : (_, _) {},
                child: const Icon(Icons.person_outline, color: Ink.dark),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name.isEmpty ? 'Ваш профиль' : profile.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      profile.phone,
                      style: const TextStyle(color: Ink.quiet),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Редактировать профиль',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _push(
                  context,
                  'Редактировать профиль',
                  _EditProfile(state, profile),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Surface(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _row(
                Icons.favorite_border,
                'Избранные организации',
                () => _push(
                  context,
                  'Избранное',
                  CatalogPage(state, favoritesOnly: true),
                ),
              ),
              _row(
                Icons.history,
                'История активности',
                () => _push(
                  context,
                  'История активности',
                  ListView(
                    padding: const EdgeInsets.all(Ink.inset),
                    children: [OperationList(state.repository)],
                  ),
                ),
              ),
              _row(
                Icons.settings_outlined,
                'Настройки приложения',
                () => _push(
                  context,
                  'Настройки приложения',
                  _Settings(state, themeMode, onThemeChanged),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Surface(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _row(
                Icons.shield_outlined,
                'Политика конфиденциальности',
                () => _push(
                  context,
                  'Политика конфиденциальности',
                  _Document(privacy: true, demo: state.repository.demo),
                ),
              ),
              _row(
                Icons.description_outlined,
                'Пользовательское соглашение',
                () => _push(
                  context,
                  'Пользовательское соглашение',
                  _Document(privacy: false, demo: state.repository.demo),
                ),
              ),
            ],
          ),
        ),
        if (openBusiness != null)
          _row(Icons.storefront_outlined, 'Кабинет бизнеса', openBusiness!),
        const SizedBox(height: 18),
        OutlinedButton(
          onPressed: demoExit ?? () => runAction(context, state.signOut),
          child: Text(
            state.repository.demo ? 'Выйти из деморежима' : 'Выйти из аккаунта',
          ),
        ),
        if (!state.repository.demo)
          TextButton(
            onPressed: () async {
              final remove = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Удалить аккаунт?'),
                  content: const Text(
                    'Профиль, карты, доступ сотрудника и баллы нельзя будет восстановить. Записи операций сохранятся без телефона и имени. Для удаления нужно войти в течение последних 10 минут.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Отмена'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Удалить'),
                    ),
                  ],
                ),
              );
              if (remove == true && context.mounted) {
                await runAction(context, () async {
                  await state.repository.deleteAccount();
                  await state.signOut();
                });
              }
            },
            child: Text(
              'Удалить аккаунт',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }

  Widget _row(IconData icon, String title, VoidCallback action) => ListTile(
    leading: Icon(icon, color: Ink.green),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: action,
  );

  void _push(BuildContext context, String title, Widget body) =>
      Navigator.of(context).push(
        CupertinoPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(title)),
            body: body,
          ),
        ),
      );
}

class _Document extends StatelessWidget {
  const _Document({required this.privacy, required this.demo});
  final bool privacy, demo;
  @override
  Widget build(BuildContext context) {
    const privacyText = String.fromEnvironment('PRIVACY_TEXT');
    const termsText = String.fromEnvironment('TERMS_TEXT');
    final text = privacy ? privacyText : termsText;
    return ListView(
      padding: const EdgeInsets.all(Ink.inset),
      children: [
        Text(
          !demo
              ? (text.isEmpty ? 'Документ пока недоступен.' : text)
              : privacy
              ? 'В деморежиме используются вымышленные данные. Изменения профиля хранятся только до закрытия приложения.'
              : 'В деморежиме можно познакомиться с приложением. Демонстрационные баллы нельзя предъявить к списанию.',
        ),
      ],
    );
  }
}

class _Settings extends StatelessWidget {
  const _Settings(this.state, this.mode, this.onChanged);
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;
  final WalletState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final profile = state.data?.profile;
      if (profile == null) return const SizedBox.shrink();
      return ListView(
        padding: const EdgeInsets.all(Ink.inset),
        children: [
          Surface(
            child: DropdownButtonFormField<ThemeMode>(
              initialValue: mode,
              decoration: const InputDecoration(labelText: 'Оформление'),
              items: const [
                DropdownMenuItem(
                  value: ThemeMode.system,
                  child: Text('Как в системе'),
                ),
                DropdownMenuItem(
                  value: ThemeMode.light,
                  child: Text('Светлое'),
                ),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Тёмное')),
              ],
              onChanged: (mode) {
                if (mode != null) onChanged(mode);
              },
            ),
          ),
          const SizedBox(height: 14),
          Surface(
            padding: EdgeInsets.zero,
            child: SwitchListTile.adaptive(
              title: const Text('Уведомления'),
              subtitle: const Text(
                'Сохранить предпочтение для будущих уведомлений о бонусах',
              ),
              value: profile.notifications,
              onChanged: state.saving
                  ? null
                  : (value) => runAction(
                      context,
                      () => state.update(
                        () => state.repository.saveProfile(
                          Profile(
                            name: profile.name,
                            phone: profile.phone,
                            photo: profile.photo,
                            notifications: value,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      );
    },
  );
}

class _EditProfile extends StatefulWidget {
  const _EditProfile(this.state, this.profile);
  final WalletState state;
  final Profile profile;
  @override
  State<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<_EditProfile> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _photo = TextEditingController(text: widget.profile.photo);
  bool _saving = false;
  @override
  void dispose() {
    _name.dispose();
    _photo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: ListView(
      padding: const EdgeInsets.all(Ink.inset),
      children: [
        TextFormField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'ФИО'),
          validator: (text) => text!.trim().isEmpty ? 'Укажите имя' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _photo,
          keyboardType: TextInputType.url,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'HTTPS-ссылка на фото'),
          validator: (text) {
            if (text!.trim().isEmpty) return null;
            final uri = Uri.tryParse(text.trim());
            return uri?.scheme == 'https' && uri!.host.isNotEmpty
                ? null
                : 'Укажите ссылку HTTPS';
          },
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  if (!_form.currentState!.validate()) return;
                  setState(() => _saving = true);
                  try {
                    await widget.state.update(
                      () => widget.state.repository.saveProfile(
                        Profile(
                          name: _name.text.trim(),
                          phone: widget.profile.phone,
                          photo: _photo.text.trim(),
                          notifications: widget.profile.notifications,
                        ),
                      ),
                    );
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(WalletState.message(e))),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
          child: Text(_saving ? 'Сохранение…' : 'Сохранить'),
        ),
      ],
    ),
  );
}
