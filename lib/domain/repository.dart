import 'models.dart';

abstract class WalletRepository {
  bool get demo;
  Future<bool> restore();
  Future<int> requestCode(String phone, {String channel = 'sms'});
  Future<void> signIn(String phone, String code);
  Future<void> deleteAccount();
  Future<void> signOut();
  Future<WalletSnapshot> snapshot();

  Future<void> orderCards(List<String> ids);
  Future<void> favorite(String id, bool value);
  Future<void> saveProfile(Profile profile);
  Future<List<Operation>> operations([String? cardId]);
  Future<Pass> pass(String cardId);
}

class WalletException implements Exception {
  const WalletException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}
