typedef Json = Map<String, dynamic>;

const categories = [
  'Кафе и рестораны',
  'Красота и здоровье',
  'Магазины',
  'Спорт и фитнес',
  'Услуги',
  'Развлечения',
];

class Business {
  const Business(
    this.id,
    this.name,
    this.mark,
    this.category,
    this.palette,
    this.description,
    this.address,
    this.contact,
    this.hours,
    this.rate,
    this.minimum, {
    this.staffRole,
    this.discount,
    this.latitude,
    this.longitude,
    this.expiresDays,
    this.cover,
    this.photos = const [],
  });
  final String id, name, mark, description, address, contact, hours;
  final int category, palette, rate, minimum;
  final String? staffRole;
  final int? expiresDays, discount;
  final double? latitude, longitude;
  final String? cover;
  final List<String> photos;

  factory Business.fromJson(Json j) => Business(
    j['id'],
    j['name'],
    j['mark'],
    j['category'],
    j['palette'],
    j['description'],
    j['address'],
    j['contact'],
    j['hours'],
    j['rate'],
    j['minimum'],
    staffRole: j['staffRole'],
    discount: j['discount'],
    latitude: (j['latitude'] as num?)?.toDouble(),
    longitude: (j['longitude'] as num?)?.toDouble(),
    expiresDays: j['expiresDays'],
    cover: j['cover'],
    photos: List<String>.from(j['photos'] ?? []),
  );

  int get benefitRate => discount ?? rate;
  String get benefit =>
      discount == null ? '$rate% баллами' : 'Скидка $discount%';
  String get terms => discount == null
      ? '$rate% от суммы покупки. Списание от $minimum баллов, '
            '1 балл = 1 ₽.${expiresDays == null ? '' : ' Баллы действуют $expiresDays дней.'}'
      : 'Постоянная скидка при предъявлении карты.';
}

class LoyaltyCard {
  const LoyaltyCard(this.id, this.businessId, this.balance, {this.nextExpiry});
  final String id, businessId;
  final int balance;
  final DateTime? nextExpiry;
  factory LoyaltyCard.fromJson(Json j) => LoyaltyCard(
    j['id'],
    j['businessId'],
    j['balance'],
    nextExpiry: DateTime.tryParse(j['nextExpiry'] as String? ?? '')?.toLocal(),
  );
}

class Operation {
  const Operation(this.amount, this.date, this.label);
  final int amount;
  final DateTime date;
  final String label;
  factory Operation.fromJson(Json j) =>
      Operation(j['amount'], DateTime.parse(j['date']).toLocal(), j['label']);
}

class Profile {
  const Profile({
    required this.name,
    required this.phone,
    this.photo = '',
    this.notifications = true,
  });
  final String name, phone, photo;
  final bool notifications;
  factory Profile.fromJson(Json j) => Profile(
    name: j['name'],
    phone: j['phone'],
    photo: j['photo'],
    notifications: j['notifications'],
  );
  Json toJson() => {
    'name': name,
    'photo': photo,
    'notifications': notifications,
  };
}

typedef Pass = ({String token, DateTime expiresAt});

class WalletSnapshot {
  const WalletSnapshot(
    this.profile,
    this.businesses,
    this.cards,
    this.favorites,
  );
  final Profile profile;
  final List<Business> businesses;
  final List<LoyaltyCard> cards;
  final Set<String> favorites;
}
