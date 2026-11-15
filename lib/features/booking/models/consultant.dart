import '../../../core/network/json_parse.dart';

class Consultant {
  final int id;
  final String name;
  final String title;
  final String specialization;
  final String bio;
  final String? avatarUrl;
  final List<int> workingDays;
  final int? consultationPrice;
  final String consultationPriceFormatted;
  final String currency;

  const Consultant({
    required this.id,
    required this.name,
    required this.title,
    this.specialization = '',
    this.bio = '',
    this.avatarUrl,
    this.workingDays = const [0, 1, 2, 3, 4],
    this.consultationPrice,
    this.consultationPriceFormatted = '',
    this.currency = 'SAR',
  });

  bool get canBookDirect =>
      consultationPrice != null && consultationPrice! > 0;

  String get priceLabel {
    if (consultationPriceFormatted.isNotEmpty) {
      return consultationPriceFormatted;
    }
    if (consultationPrice == null) return '';
    final sar = consultationPrice! / 100;
    final text = sar == sar.roundToDouble()
        ? sar.toInt().toString()
        : sar.toStringAsFixed(2);
    return '$text $currency';
  }

  factory Consultant.fromJson(Map<String, dynamic> json) => Consultant(
        id: asInt(json['id']),
        name: asString(json['name']),
        title: asString(json['title']),
        specialization: asString(json['specialization']),
        bio: asString(json['bio']),
        avatarUrl: (json['avatar_thumb_url'] ?? json['avatar_url']) as String?,
        workingDays: json['working_days'] is List
            ? (json['working_days'] as List).map(asInt).toList()
            : const [],
        consultationPrice: asIntOrNull(json['consultation_price']),
        consultationPriceFormatted:
            asString(json['consultation_price_formatted']),
        currency: asString(json['currency'], 'SAR'),
      );
}
