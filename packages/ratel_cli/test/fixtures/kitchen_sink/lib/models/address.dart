import 'package:ratel/ratel.dart';

final class Address {
  const Address({required this.street, @NotBlank() this.city = 'Lisbon'});

  @NotBlank()
  final String street;
  final String city;
}
