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
  bool _disposed = false;
  int _revision = 0;
  bool _refreshing = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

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
    final revision = ++_revision;
    try {
      final result = await repository.snapshot();
      if (revision == _revision && signedIn) data = result;
    } on WalletException catch (e) {
      if (e.status != 401) rethrow;
      if (revision != _revision || !signedIn) return;
      await signOut();
    }
  }

  Future<void> refresh() async {
    if (!signedIn || _refreshing || saving) return;
    _refreshing = true;
    try {
      await _load();
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String phone, String code) async {
    await repository.signIn(phone, code);
    signedIn = true;
    await initialize();
  }

  Future<void> signOut() async {
    _revision++;
    signedIn = false;
    data = null;
    notifyListeners();
    await repository.signOut();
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
