import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/models.dart';
import '../domain/repository.dart';

const demoBusinesses = [
  Business(
    'dvor',
    'Двор',
    'Д',
    0,
    0,
    'Кофе обжаривают небольшими партиями, а хлеб для завтраков пекут каждое утро.',
    'Жулебино · демолокация',
    'Контакты для демо недоступны',
    'Ежедневно 08:00–21:00',
    7,
    100,
    latitude: 55.6833,
    longitude: 37.8559,
  ),
  Business(
    'myata',
    'Мята',
    'М',
    1,
    1,
    'Студия ухода с процедурами для волос, рук и кожи.',
    'Жулебино · демолокация',
    'Контакты для демо недоступны',
    'Ежедневно 10:00–20:00',
    5,
    200,
    discount: 3,
    latitude: 55.6862,
    longitude: 37.8513,
  ),
  Business(
    'forma',
    'Форма',
    'Ф',
    3,
    2,
    'Тренировки в малых группах, пилатес и занятия с тренером.',
    'Жулебино · демолокация',
    'Контакты для демо недоступны',
    'Ежедневно 07:00–22:00',
    10,
    150,
    latitude: 55.6803,
    longitude: 37.8615,
  ),
  Business(
    'polka',
    'Полка',
    'П',
    2,
    3,
    'Книги, открытки и небольшие подарки от локальных мастеров.',
    'Жулебино · демолокация',
    'Контакты для демо недоступны',
    'Вт–Вс 11:00–20:00',
    4,
    50,
  ),
  Business(
    'ritm',
    'Ритм',
    'Р',
    5,
    4,
    'Настольные игры и вечерние встречи для соседей.',
    'Жулебино · демолокация',
    'Контакты для демо недоступны',
    'Пт–Вс 12:00–22:00',
    5,
    100,
  ),
  Business(
    'tochka',
    'Точка',
    'Т',
    4,
    5,
    'Мастерская по ремонту одежды и текстиля.',
    'Жулебино · демолокация',
    'Контакты для демо недоступны',
    'Вт–Сб 10:00–19:00',
    6,
    100,
  ),
];

class DemoRepository implements WalletRepository {
  var _profile = const Profile(name: 'Александра', phone: '+7 900 000-00-00');
  final _favorites = <String>{'dvor'};
  final _cards = <LoyaltyCard>[
    const LoyaltyCard('demo-dvor', 'dvor', 840),
    const LoyaltyCard('demo-myata', 'myata', 320),
    const LoyaltyCard('demo-forma', 'forma', 180),
  ];

  static const _storage = FlutterSecureStorage();
  static const _session = 'julebino.demo.signed-in';

  @override
  bool get demo => true;
  @override
  Future<bool> restore() async => await _storage.read(key: _session) == 'yes';
  @override
  Future<int> requestCode(String phone, {String channel = 'sms'}) async => 5;
  @override
  Future<void> signIn(String phone, String code) async {
    if (code != '123456') {
      throw const WalletException('Введите код деморежима 123456.');
    }
    await _storage.write(key: _session, value: 'yes');
  }

  @override
  Future<void> deleteAccount() => signOut();
  @override
  Future<void> signOut() => _storage.delete(key: _session);
  @override
  Future<WalletSnapshot> snapshot() async => WalletSnapshot(
    _profile,
    demoBusinesses,
    List.of(_cards),
    Set.of(_favorites),
  );
  @override
  Future<void> orderCards(List<String> ids) async {
    _cards.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
  }

  @override
  Future<void> favorite(String id, bool value) async {
    value ? _favorites.add(id) : _favorites.remove(id);
  }

  @override
  Future<void> saveProfile(Profile profile) async => _profile = profile;
  @override
  Future<List<Operation>> operations([String? cardId]) async {
    final date = DateTime.now();
    return [
      if (cardId == null || cardId == 'demo-dvor') ...[
        Operation(
          140,
          date.subtract(const Duration(days: 1)),
          'Начисление · Двор',
        ),
        Operation(
          -100,
          date.subtract(const Duration(days: 4)),
          'Списание · Двор',
        ),
        Operation(
          800,
          date.subtract(const Duration(days: 8)),
          'Начисление · Двор',
        ),
      ],
      if (cardId == null || cardId == 'demo-myata')
        Operation(
          320,
          date.subtract(const Duration(days: 2)),
          'Начисление · Мята',
        ),
      if (cardId == null || cardId == 'demo-forma')
        Operation(
          180,
          date.subtract(const Duration(days: 3)),
          'Начисление · Форма',
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<Pass> pass(String cardId) => throw const WalletException(
    'QR для кассы доступен после подключения организации.',
  );
}
