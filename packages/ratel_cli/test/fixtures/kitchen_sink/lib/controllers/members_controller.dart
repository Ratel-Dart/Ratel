import 'package:ratel/ratel.dart';

import '../constraints/slug.dart';
import '../models/new_member.dart';

@Controller('/members')
class MembersController {
  @Post('/')
  Future<Response<NewMember>> create(@Body() NewMember member) async =>
      Response.json(statusCode: 201, data: member);

  @Get('/')
  Future<Response> list(
    @Param() @Min(1) @Max(100) int? limit,
    @Param() bool? active,
    @Header('X-Team') @Slug() String? team,
    @CookieParam('session') @Size(min: 4) String? session,
  ) async =>
      Response.json(data: {
        'limit': limit,
        'active': active,
        'team': team,
        'session': session,
      });

  @Put('/:id')
  Future<Response> replace(
    @PathParam('id') @Min(1) int id,
    @Body() NewMember member,
  ) async =>
      Response.json(data: {'id': id, 'name': member.name});
}
