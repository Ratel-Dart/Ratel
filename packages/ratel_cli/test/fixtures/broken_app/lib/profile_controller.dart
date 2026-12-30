import 'package:ratel/ratel.dart';

import 'profile.dart';

@Controller('/profiles')
class ProfileController {
  @Post('/')
  Future<Response> save(@Body() Profile profile) async =>
      Response.json(data: {'summary': profile.summary});
}
