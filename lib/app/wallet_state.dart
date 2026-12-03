import 'package:flutter/foundation.dart';

import '../domain/models.dart';
import '../domain/repository.dart';

class WalletState extends ChangeNotifier {
  WalletState(this.repository);
  final WalletRepository repository;
  WalletSnapshot? data;
  bool signedIn = false;
  bool loading = true;
  bool saving = false;
  String? error;

  Future<void> initialize() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      signedIn = await repository.restore();
      if (signedIn) await _load();
    } catch (e) {
      error = message(e);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _load() async {
    try {
      data = await repository.snapshot();
    } on WalletException catch (e) {
      if (e.status != 401) rethrow;
      await repository.signOut();
      signedIn = false;
      data = null;
    }
  }

  Future<void> refresh() async {
    try {
      await _load();
    } finally {
      notifyListeners();
    }
  }

  Future<void> signIn(String phone, String code) async {
    await repository.signIn(phone, code);
    signedIn = true;
    await initialize();
  }

  Future<void> signOut() async {
    await repository.signOut();
    signedIn = false;
    data = null;
    notifyListeners();
  }

  Future<void> update(Future<void> Function() action) async {
    if (saving) return;
    saving = true;
    notifyListeners();
    try {
      await action();
      await _load();
    } finally {
      saving = false;
      notifyListeners();
    }
  }

  static String message(Object error) => error is WalletException
      ? error.message
      : 'Не удалось завершить действие. Попробуйте ещё раз.';
}
