enum BillerFrequency {
  weekly('Weekly'),
  monthly('Monthly'),
  quarterly('Quarterly'),
  yearly('Yearly');

  const BillerFrequency(this.label);
  final String label;
}

class Biller {
  const Biller({
    required this.id,
    required this.name,
    required this.frequency,
    required this.billDate,
    required this.reminderRequired,
    this.reminderDays,
    this.startDate,
  });

  final String id;
  final String name;
  final BillerFrequency frequency;
  // ISO weekday for weekly billers; day of month for other frequencies.
  final int billDate;
  final bool reminderRequired;
  final int? reminderDays;
  // First occurrence for quarterly and yearly billers, in YYYY-MM-DD format.
  final String? startDate;

  static const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  String get billDateLabel => frequency == BillerFrequency.weekly
      ? weekdays[billDate - 1]
      : 'Day $billDate';

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'frequency': frequency.name,
    'billDate': billDate,
    'reminderRequired': reminderRequired,
    'reminderDays': reminderDays,
    'startDate': startDate,
  };

  factory Biller.fromMap(Map<String, dynamic> data) {
    final id = data['id'];
    final name = data['name'];
    final frequencyName = data['frequency'];
    final billDate = data['billDate'];
    final reminderRequired = data['reminderRequired'];
    final reminderDays = data['reminderDays'];
    final startDate = data['startDate'];
    final frequency = BillerFrequency.values
        .where((value) => value.name == frequencyName)
        .firstOrNull;
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        frequency == null ||
        billDate is! int ||
        billDate < 1 ||
        billDate > (frequency == BillerFrequency.weekly ? 7 : 30) ||
        reminderRequired is! bool ||
        (reminderDays != null && (reminderDays is! int || reminderDays < 1)) ||
        (!reminderRequired && reminderDays != null) ||
        (startDate != null &&
            (startDate is! String || !_validDate(startDate)))) {
      throw const FormatException('Invalid biller data.');
    }
    return Biller(
      id: id,
      name: name,
      frequency: frequency,
      billDate: billDate,
      reminderRequired: reminderRequired,
      reminderDays: reminderDays as int?,
      startDate: startDate as String?,
    );
  }

  static bool _validDate(String value) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
    final date = DateTime.tryParse(value);
    return date != null &&
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}' ==
            value;
  }
}

class BillerCollection {
  BillerCollection(List<Biller> billers)
    : billers = List.unmodifiable(billers) {
    if (billers.isEmpty ||
        billers.map((biller) => biller.id).toSet().length != billers.length) {
      throw const FormatException(
        'A user must have at least one unique biller.',
      );
    }
  }

  final List<Biller> billers;

  BillerCollection add(Biller biller) {
    if (billers.any((existing) => existing.id == biller.id)) {
      throw StateError('Biller already exists.');
    }
    return BillerCollection([...billers, biller]);
  }

  BillerCollection update(Biller biller) {
    if (!billers.any((existing) => existing.id == biller.id)) {
      throw StateError('This biller no longer exists.');
    }
    return BillerCollection([
      for (final existing in billers)
        if (existing.id == biller.id) biller else existing,
    ]);
  }

  BillerCollection delete(String id, String replacementId) {
    if (billers.length <= 1) {
      throw StateError('At least one biller must remain.');
    }
    if (id == replacementId ||
        !billers.any((biller) => biller.id == id) ||
        !billers.any((biller) => biller.id == replacementId)) {
      throw StateError('The biller or replacement no longer exists.');
    }
    return BillerCollection(
      billers.where((biller) => biller.id != id).toList(),
    );
  }
}
