# Using the ratel command

Install it once:

```sh
dart pub global activate ratel_cli
```

## A Ratel API

```sh
ratel create my_api
cd my_api
ratel dev
```

`ratel create` writes a controller, a DTO, an entrypoint and a test. While
`ratel dev` runs, `curl "http://localhost:8080/hello?name=Ada"` answers
`{"message":"Hello, Ada!"}`, and every saved change restarts the server.

`lib/controllers/hello_controller.dart` is all the routing there is:

```dart
import 'package:my_api/dtos/greeting.dart';
import 'package:ratel/ratel.dart';

@Controller('/hello')
class HelloController {
  @Get('/')
  Future<Greeting> hello(@Param() String? name) async =>
      Greeting(message: 'Hello, ${name ?? 'world'}!');
}
```

Run the tests, then compile a native binary into `build/`:

```sh
ratel test
ratel build
```

## A program that only uses ratel_orm

The same commands work without the framework. See the
[ratel_orm example](https://github.com/Ratel-Dart/ratel_orm/tree/master/example),
where `ratel dev` generates the row mapping of an `@Entity` class.
