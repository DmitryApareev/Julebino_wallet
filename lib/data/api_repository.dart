import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/models.dart';
import '../domain/repository.dart';

class ApiRepository implements WalletRepository {
  ApiRepository(this.origin, {this.staff = false}) {
    if (origin.scheme != 'https' &&
        !(origin.scheme == 'http' &&
            ['localhost', '127.0.0.1'].contains(origin.host))) {
      throw ArgumentError('Укажите HTTPS-адрес API.');
    }
  }
  final Uri origin;
  final bool staff;
  final _client = http.Client();
  final _storage = const FlutterSecureStorage();
  String get _sessionKey => staff
      ? 'julebino.staff.${origin.origin}'
      : 'julebino.member.${origin.origin}';
  String get _authPath => staff ? 'staff/auth' : 'auth';
  String? _token;

  Future<dynamic> _request(String method, String path, [Json? body]) async {
    try {
      final request = http.Request(method, origin.resolve('/v1/$path'));
      request.followRedirects = false;
      request.headers['Accept'] = 'application/json';
      if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final response = await (() async => http.Response.fromStream(
        await _client.send(request),
      ))().timeout(const Duration(seconds: 12));
      if (response.statusCode >= 300 && response.statusCode < 400) {
        throw const WalletException('Проверьте адрес сервера.');
      }
      if (response.statusCode == 204) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 400) {
        throw WalletException(
          data['error'] ?? 'Ошибка сервера.',
          status: response.statusCode,
        );
      }
      return data;
    } on TimeoutException {
      throw const WalletException('Сервер долго отвечает. Попробуйте ещё раз.');
    } on http.ClientException {
      throw const WalletException('Проверьте подключение к интернету.');
    } on FormatException {
      throw const WalletException('Сервер вернул неожиданный ответ.');
    }
  }

  @override
  bool get demo => false;
  @override
  Future<bool> restore() async {
    _token = await _storage.read(key: _sessionKey);
    return _token != null;
  }

  @override
  Future<int> requestCode(String phone, {String channel = 'sms'}) async =>
      (await _request('POST', '$_authPath/code', {
        'phone': phone,
        'channel': channel,
      }))['retryAfter'];
  @override
  Future<void> signIn(String phone, String code) async {
    final data = await _request('POST', '$_authPath/verify', {
      'phone': phone,
      'code': code,
    });
    await _storage.write(key: _sessionKey, value: data['token']);
    _token = data['token'];
  }

  @override
  Future<void> deleteAccount() async {
    await _request('DELETE', 'account');
    _token = null;
    await _storage.delete(key: _sessionKey);
  }

  @override
  Future<void> signOut() async {
    final revoke = _revokeSession();
    _token = null;
    await _storage.delete(key: _sessionKey);
    await revoke;
  }

  Future<void> _revokeSession() async {
    try {
      if (_token != null) await _request('DELETE', 'session');
    } on WalletException {
      // Local logout remains available during outages.
    }
  }

  @override
  Future<WalletSnapshot> snapshot() async {
    if (staff) {
      final businesses = await _request('GET', 'staff/businesses') as List;
      return WalletSnapshot(
        const Profile(name: '', phone: ''),
        businesses.map((j) => Business.fromJson(j)).toList(),
        [],
        {},
      );
    }
    final data = await _request('GET', 'wallet');
    return WalletSnapshot(
      Profile.fromJson(data['profile']),
      (data['businesses'] as List).map((j) => Business.fromJson(j)).toList(),
      (data['cards'] as List).map((j) => LoyaltyCard.fromJson(j)).toList(),
      Set<String>.from(data['favorites']),
    );
  }

  Future<int> checkDiscount(String id, String pass) async => (await _request(
    'POST',
    'staff/businesses/$id/discount-checks',
    {'pass': pass},
  ))['discount'];

  Future<void> editBusiness(String id, Json fields) async =>
      _request('PUT', 'staff/businesses/$id', fields);
  @override
  Future<void> orderCards(List<String> ids) async =>
      _request('PUT', 'cards/order', {'ids': ids});
  @override
  Future<void> favorite(String id, bool value) async =>
      _request('PUT', 'favorites/$id', {'value': value});
  @override
  Future<void> saveProfile(Profile profile) async =>
      _request('PUT', 'profile', profile.toJson());
  @override
  Future<List<Operation>> operations([String? cardId]) async =>
      ((await _request(
        'GET',
        cardId == null ? 'operations' : 'cards/$cardId/operations',
      )) as List).map((j) => Operation.fromJson(j)).toList();
  @override
  Future<Pass> pass(String cardId) async {
    final data = await _request('POST', 'cards/$cardId/pass');
    return (
      token: data['token'] as String,
      expiresAt: DateTime.parse(data['expiresAt']),
    );
  }
}
