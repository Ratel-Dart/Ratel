import 'package:ratel/ratel.dart';

import 'capitalized.dart';

final class Profile {
  const Profile({required this.age, required this.bio, required this.city});

  @Email()
  final int age;
  @Size(min: 5, max: 2)
  final String bio;
  @Capitalized.word
  final String city;

  @NotBlank()
  String get summary => '$city, $age: $bio';
}
