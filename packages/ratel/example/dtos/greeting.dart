import 'package:ratel/ratel.dart';

final class Greeting {
  const Greeting({required this.message});

  @NotBlank()
  @Size(max: 140)
  final String message;
}
