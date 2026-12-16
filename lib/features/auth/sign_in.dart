import 'dart:async';

import 'package:material_ui/material_ui.dart' hide Ink;
import 'package:flutter/services.dart';

import '../../app/wallet_state.dart';
import '../../core/design.dart';

class SignInPage extends StatefulWidget {
  const SignInPage(this.state, {super.key, this.openBusiness});
  final WalletState? state;
  final VoidCallback? openBusiness;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _input = TextEditingController();
  String? _phone;
  String? _error;
  DateTime? _retryAt;
  Timer? _timer;
  bool _busy = false;
  String _channel = 'sms';

  @override
  void dispose() {
    _input.dispose();
    _timer?.cancel();
    super.dispose();
  }

  int get _remaining =>
      (_retryAt?.difference(DateTime.now()).inSeconds ?? 0).clamp(0, 300);

  Future<void> _submit({bool resend = false}) async {
    final state = widget.state!;
    final input = _input.text.trim();
    var phone = _phone;
    if (phone == null) {
      final digits = input.replaceAll(RegExp(r'\D'), '');
      if (digits.length != 11 || !'78'.contains(digits[0])) {
        setState(() => _error = 'Введите российский номер из 11 цифр.');
        return;
      }
      phone = '+7${digits.substring(1)}';
    } else if (!resend && !RegExp(r'^\d{6}$').hasMatch(input)) {
      setState(() => _error = 'Введите шестизначный код.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (resend || _phone == null) {
        final seconds = await state.repository.requestCode(
          phone,
          channel: _channel,
        );
        if (!mounted) return;
        _input.clear();
        _timer?.cancel();
        setState(() {
          _phone = phone;
          _retryAt = DateTime.now().add(Duration(seconds: seconds));
        });
        _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (_remaining == 0) timer.cancel();
          setState(() {});
        });
      } else {
        await state.signIn(phone, input);
      }
    } catch (e) {
      if (mounted) setState(() => _error = WalletState.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(Ink.inset, 25, Ink.inset, 24),
      children: [
        const Wordmark(),
        const SizedBox(height: 48),
        Heading(
          _phone == null ? 'Войти в приложение' : 'Введите код',
          subtitle: _phone == null
              ? 'Вход и регистрация по номеру телефона'
              : 'Код отправлен на $_phone',
        ),
        const SizedBox(height: 24),
        if (widget.state != null) ...[
          if (widget.state!.repository.demo)
            const Surface(
              child: Text('Деморежим. Введите тестовый номер и код 123456.'),
            ),
          if (_phone == null &&
              !widget.state!.repository.demo &&
              const bool.fromEnvironment('TELEGRAM_ENABLED'))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'sms', label: Text('SMS')),
                  ButtonSegment(value: 'telegram', label: Text('Telegram')),
                ],
                selected: {_channel},
                onSelectionChanged: _busy
                    ? null
                    : (values) => setState(() => _channel = values.single),
              ),
            ),
          TextField(
            controller: _input,
            enabled: !_busy,
            keyboardType: _phone == null
                ? TextInputType.phone
                : TextInputType.number,
            autofillHints: [
              _phone == null
                  ? AutofillHints.telephoneNumber
                  : AutofillHints.oneTimeCode,
            ],
            inputFormatters: _phone == null
                ? []
                : [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
            onSubmitted: _busy ? null : (_) => _submit(),
            decoration: InputDecoration(
              labelText: _phone == null
                  ? 'Номер телефона'
                  : 'Код подтверждения',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(
              _busy
                  ? 'Подождите…'
                  : _phone == null
                  ? 'Получить код'
                  : 'Войти',
            ),
          ),
          if (_phone != null) ...[
            TextButton(
              onPressed: _busy || _remaining > 0
                  ? null
                  : () => _submit(resend: true),
              child: Text(
                _remaining > 0
                    ? 'Отправить снова через $_remaining с'
                    : 'Отправить код снова',
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _phone = null;
                      _input.clear();
                      _error = null;
                    }),
              child: const Text('Изменить номер'),
            ),
          ],
        ],
        if (widget.openBusiness != null)
          OutlinedButton(
            onPressed: widget.openBusiness,
            child: const Text('Кабинет бизнеса'),
          ),
      ],
    ),
  );
}
