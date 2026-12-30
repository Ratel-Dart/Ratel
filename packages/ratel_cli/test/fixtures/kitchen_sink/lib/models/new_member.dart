import 'package:ratel/ratel.dart';

import '../constraints/slug.dart';
import 'address.dart';
import 'legacy_contact.dart';

final class NewMember {
  NewMember({
    required this.name,
    required this.email,
    required this.handle,
    this.age,
    this.address,
    this.contact,
    this.tags = const [],
    this.previous = const [],
    this.offices = const {},
  });

  @NotBlank()
  @Size(max: 20)
  final String name;
  @Email()
  final String email;
  @Slug(separators: ['-', '_'])
  final String handle;
  @Min(18, message: 'must be an adult')
  final int? age;
  final Address? address;
  final LegacyContact? contact;
  @Size(max: 2)
  final List<String> tags;
  final List<Address> previous;
  final Map<String, Address> offices;
  @Matches('[a-z]{2}')
  String language = 'en';
}
