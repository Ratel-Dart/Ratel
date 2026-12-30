import 'package:ratel/ratel.dart';

import '../services/greeting_service.dart';
import '../services/visit_counter.dart';

@Controller('/greet')
class GreetingController {
  GreetingController(this.service, this.counter);

  final GreetingService service;
  final VisitCounter counter;

  @Get('')
  Future<Response> greet({@Param() String? name}) async =>
      Response.text(data: service.greet(name));

  @Get('/visits')
  Future<Response> visits() async =>
      Response.json(data: {'visits': counter.visits});
}
