import 'package:flutter/material.dart';

/// Monochrome symbols used for jars and occasions. The key is what gets
/// stored in the database (in the old `emoji` column).
const symbolIcons = <String, IconData>{
  'savings': Icons.savings_rounded,
  'beach': Icons.beach_access_rounded,
  'phone': Icons.smartphone_rounded,
  'bike': Icons.two_wheeler_rounded,
  'ring': Icons.diamond_outlined,
  'study': Icons.school_rounded,
  'home': Icons.home_rounded,
  'car': Icons.directions_car_rounded,
  'game': Icons.sports_esports_rounded,
  'flight': Icons.flight_rounded,
  'safety': Icons.health_and_safety_rounded,
  'festival': Icons.celebration_rounded,
  'wedding': Icons.favorite_rounded,
  'cake': Icons.cake_rounded,
  'tree': Icons.park_rounded,
  'temple': Icons.temple_hindu_rounded,
  'gift': Icons.card_giftcard_rounded,
};

const goalSymbols = [
  'savings',
  'beach',
  'phone',
  'bike',
  'ring',
  'study',
  'home',
  'car',
  'game',
  'flight',
  'safety',
];
const occasionSymbols = [
  'festival',
  'wedding',
  'flight',
  'cake',
  'tree',
  'temple',
  'study',
  'home',
  'gift',
];

// Rows saved before the switch to icons still hold emoji.
const _legacyEmoji = {
  '🏖️': 'beach',
  '📱': 'phone',
  '🏍️': 'bike',
  '💍': 'ring',
  '🎓': 'study',
  '🏠': 'home',
  '🚗': 'car',
  '🎮': 'game',
  '✈️': 'flight',
  '🛟': 'safety',
  '🪔': 'festival',
  '💒': 'wedding',
  '🎂': 'cake',
  '🎄': 'tree',
  '🕌': 'temple',
};

IconData symbolIcon(String key) =>
    symbolIcons[key] ?? symbolIcons[_legacyEmoji[key]] ?? Icons.savings_rounded;

/// Square, outlined icon badge used in lists and cards.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final bool filled;
  const IconBadge(this.icon, {super.key, this.size = 44, this.filled = false});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: filled ? Colors.white : const Color(0xFF161616),
      borderRadius: BorderRadius.circular(size * 0.3),
      border: Border.all(color: filled ? Colors.white : const Color(0x22FFFFFF)),
    ),
    child: Icon(icon, size: size * 0.48, color: filled ? Colors.black : Colors.white),
  );
}
