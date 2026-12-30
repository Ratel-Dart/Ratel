import '../models/greeter.dart';
import 'visit_counter.dart';

final class GreetingService {
  GreetingService(
    this.greeter, {
    required this.counter,
    this.stranger = 'world',
  });

  final Greeter greeter;
  final VisitCounter counter;
  final String stranger;

  String greet(String? name) {
    counter.visits++;
    return '${greeter.salutation}, ${name ?? stranger}';
  }
}
