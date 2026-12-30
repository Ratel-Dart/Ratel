import 'package:ratel/ratel.dart';

import 'address.dart';

final class LegacyContact {
  const LegacyContact(this.phoneNumber, {this.offices = const []});

  factory LegacyContact.fromJson(Map<String, dynamic> json) => LegacyContact(
        json['phone_number'] as String,
        offices: [
          for (final street in json['office_streets'] as List? ?? const [])
            Address(street: street as String),
        ],
      );

  @Matches(r'\+\d{6,15}')
  final String phoneNumber;
  final List<Address> offices;

  Map<String, Object?> toJson() => {
        'phone_number': phoneNumber,
        'office_streets': [for (final office in offices) office.street],
      };
}
