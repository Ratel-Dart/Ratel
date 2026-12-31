<h1 align="center">Ratel</h1>

<p align="center">
    <img 
    align="center"
    height="200" 
    src="./assets/Ratel.png"/>
</p>

Ratel is a lightweight, annotation-driven backend framework for Dart. It provides
a clean way to build RESTful APIs, with built-in support for:

- **HTTP routing** via `@Get` / `@Post` / `@Put` / `@Delete` / `@Patch` /
  `@Head` / `@Options`, with path parameters (`/users/:id`) and `@Controller`
  prefixes
- **JSON bodies without boilerplate**: request and response classes are
  converted by code generated from the route signatures, with no annotation
- **Declarative validation** with `@NotBlank`, `@Size`, `@Min`, `@Email` and
  constraints of your own, answered with every problem at once
- **No database lock-in**: the framework has no database layer, so any client
  plugs in through dependency injection and the startup and shutdown hooks.
  The separate [`ratel_orm`](https://github.com/Ratel-Dart/ratel_orm) package is
  one option.
- **Dependency injection** through plain constructors: controllers, services and
  repositories are built for you, with no annotation
- **JWT authentication**
- **Native binaries**: `ratel build` compiles the whole app ahead of time

> **Status:** the `2.0.0-dev` line is an active hardening effort (routing,
> performance, security and tooling). APIs are changing — see the
> [CHANGELOG](CHANGELOG.md). For the stable API use `1.0.3`.

## Install

The `ratel` command comes from the [`ratel_cli`](https://pub.dev/packages/ratel_cli) package:

```sh
dart pub global activate ratel_cli
```

## Quick start

```sh
ratel create my_api
cd my_api
ratel dev
```

A DTO and a controller, each in its own file, are all the code there is.
`lib/dtos/greeting.dart`:

```dart
final class Greeting {
  const Greeting({required this.message});

  final String message;
}
```

`lib/controllers/hello_controller.dart`:

```dart
import 'package:my_api/dtos/greeting.dart';
import 'package:ratel/ratel.dart';

@Controller()
class HelloController {
  @Get('/hello')
  Future<Greeting> hello(@Param() String? name) async =>
      Greeting(message: 'Hello, ${name ?? 'world'}!');

  @Post('/echo')
  Future<Response<Greeting>> echo(@Body() Greeting body) async =>
      Response.json(statusCode: 201, data: body);
}
```

The entrypoint in `bin/server.dart` only starts the server:

```dart
Future<void> main() async {
  final server = RatelServer(port: 8080);
  await server.startServer();
}
```

`curl "http://localhost:8080/hello?name=Ada"` answers
`{"message":"Hello, Ada!"}`. `Greeting` needs no annotation: Ratel converts
it because a route returns it and takes it as `@Body()` (see [JSON](#json)).

`ratel dev` restarts the server on every change. A complete runnable version
lives in [`example/`](example): `main.dart` starts the server, and the
controller and the DTO sit in their own folders, found without any import.

## Commands

| Command | What it does |
| --- | --- |
| `ratel create <name>` | Scaffold a new application. |
| `ratel dev [entrypoint] [-- args]` | Run the app and restart it on every change. |
| `ratel build [entrypoint]` | Compile a native binary into `build/`. |
| `ratel test [paths] [-- args]` | Run the tests with the routes wired, so a test can start a `RatelServer` and call it. |

Ratel finds every `@Controller` class in `lib/` and next to the entrypoint,
including files nothing imports, and wires their routes before `main` runs. It
reads the annotations with the Dart analyzer instead of reflection, which is
what lets an app compile to a native binary, and it keeps the wiring under
`.dart_tool/ratel/`: nothing is generated into your project, there is no
build_runner, and there is no step to run by hand. Start the app through
`ratel`; a plain `dart run bin/server.dart` skips discovery.

Started any other way, `RatelServer` stops with an error that points at
`ratel dev` instead of serving nothing. A test or tool that wants routes
without the CLI builds them by hand and passes them in:

```dart
final server = RatelServer(
  port: 0,
  registry: RatelRegistry()
    ..register(Route(
      method: 'GET',
      path: '/ping',
      handler: (ctx) async => Response.json(data: {'ok': true}),
    )),
);
```

When a file changes, `ratel dev` re-analyzes only what changed and restarts
the server. If the change does not compile, it prints the errors as
`file:line` and keeps the previous server running.

## Routing

Routes are declared by annotating controller methods. A class-level
`@Controller` adds a shared prefix, `:name` segments become path parameters
(bound with `@PathParam`), and `@Param` reads the query string. A request to a
known path with an unsupported method returns `405` with an `Allow` header.
When several routes match a path, the most specific one wins: a literal
segment beats a `:name` segment, so `/users/me` reaches its own route even if
`/users/:id` is declared first. Path segments are percent-decoded before they
are matched, in the request and in the route, and a path whose escapes do not
decode to valid UTF-8 answers `400`. A decoded parameter can contain `/` and
`..` (from `..%2Fsecret`), so check it before using it in a file path.

A parameter can be a `String`, `int`, `double`, `num`, `bool`, `DateTime`,
`Uri`, `BigInt` or an enum, and is read by the same rules as a field of a
[form](#json): `?active=banana` answers `400` for a `bool`, a `DateTime` is an
ISO-8601 string, an enum is the name of one of its values, and a blank value
(`?limit=`) counts as a missing one. The `ratel` CLI refuses any other type,
such as a list or a class, at build time. A header sent more than once arrives
as one value, joined with commas.

```dart
@Controller('/api/v1')
class UserController {
  @Get('/users/:id')
  Future<Response> byId(@PathParam('id') int id) async =>
      Response.json(data: {'id': id});
}
```

A parameter typed `RequestContext` receives the context for the request — the
raw `HttpRequest`, the matched route, the path parameters, the JWT claims and
the middleware state bag — without an annotation.

```dart
@Get('/me')
Future<Response> me(RequestContext ctx) async =>
    Response.json(data: {'sub': ctx.claims?['sub']});
```

A `HEAD` request with no `@Head` route of its own is answered from the `GET`
route for the same path, with its status and headers but no body.

A `multipart/form-data` upload is parsed into a `MultipartData` parameter, which
carries the text `fields` and the uploaded `files`. The server's
`maxRequestBodyBytes` limit applies across every part together.

```dart
@Post('/avatar')
Future<Response> avatar(MultipartData form) async {
  final file = form.file('avatar');
  await File('uploads/${file!.filename}').writeAsBytes(file.bytes);
  return Response.json(data: {'saved': file.filename});
}
```

## Responses

A handler returns a value, which is sent as a `200` JSON response, or a
`Response` when it needs another status, headers or representation.
`Response<T>` carries the payload type, the way Spring's `ResponseEntity<T>`
does, so Ratel still knows which class to encode (see [JSON](#json)):

```dart
@Post('/')
Future<Response<Item>> create(@Body() Item item) async =>
    Response.json(statusCode: 201, data: item);
```

`Response.json`, `Response.text`, `Response.html` and `Response.bytes` pick the
representation, `Response.redirect` sends a `Location`, and `withCookie`
attaches a `Set-Cookie` header built with the flags the response needs.

```dart
@Post('/sign-in')
Future<Response> signIn() async => Response.json(data: {'ok': true}).withCookie(
      Cookie('session', token)
        ..httpOnly = true
        ..secure = true
        ..sameSite = SameSite.strict,
    );
```

Text is always sent as UTF-8. The JSON, text, HTML and event-stream responses
declare `charset=utf-8`, a `text/*`, JSON or `+json` content type of your own
gets it too, and a string body is labelled UTF-8 whatever charset was given. To
send another encoding, encode the body yourself and return it as bytes.

A handler streams Server-Sent Events by returning `Response.sse`. Each value of
the stream is sent as one `data:` frame and the connection stays open until the
stream closes.

```dart
@Get('/prices')
Future<Response> prices() async => Response.sse(priceTicks.map(jsonEncode));
```

## JSON

Ratel converts bodies to and from JSON with code the CLI generates from the
route signatures, the way Spring does with Jackson. There is no annotation, and
no `toJson` or `fromJson` to write. The generated code starts from:

- the type of every `@Body()` parameter, which is decoded from the request;
- the return type of every route, which is encoded into the response. Ratel
  looks through `Future<T>`, `FutureOr<T>`, `Response<T>` and the elements
  of a `List`, `Set`, `Iterable` or `Map<String, T>`.

From there it follows the fields of each class, however deep they nest:

```dart
enum Status { draft, published }

final class Tag {
  const Tag({required this.name});

  final String name;
}

final class Article {
  const Article({
    required this.id,
    required this.title,
    this.tags = const [],
    this.status = Status.draft,
    this.publishedAt,
  });

  final int id;
  final String title;
  final List<Tag> tags;
  final Status status;
  final DateTime? publishedAt;

  String get slug => title.toLowerCase().replaceAll(' ', '-');
}

@Controller('/articles')
class ArticleController {
  @Get('/:id')
  Future<Article> byId(@PathParam('id') int id) async =>
      Article(id: id, title: 'Hello Ratel');

  @Get('/')
  Future<List<Article>> all() async => const [];

  @Post('/')
  Future<Response<Article>> create(@Body() Article article) async =>
      Response.json(statusCode: 201, data: article);
}
```

`GET /articles/1` answers:

```json
{"id":1,"title":"Hello Ratel","tags":[],"status":"draft","publishedAt":null,"slug":"hello-ratel"}
```

**Types.** `String`, `int`, `double`, `num` and `bool` map to their JSON
counterparts, `DateTime` to an ISO-8601 string, `Uri` and `BigInt` to strings,
and an enum to its `name`. `List`, `Set` and `Iterable` become arrays,
`Map<String, T>` becomes an object, and `Object` or `dynamic` passes through
as is. Every one of them may be nullable. Records, functions, streams, maps
with keys other than `String`, abstract and sealed classes, and a generic
class that nests itself with growing type arguments (a `Node<List<T>>` field
inside `Node<T>`) are build errors that name the path to the field. A record
field `range` on `Article` would report:

```
ArticleController.byId -> Article.range has type (int, int), which Ratel cannot convert to JSON.
```

**Encoding.** Every public field and getter, inherited ones included, becomes
a key of the same name, so `slug` above is part of the response.

**Decoding.** Ratel calls the public unnamed constructor, which may be a
factory, and passes each parameter the key of the field it sets: `this.id`,
`super.id`, or a plain parameter named like a field. That makes immutable
DTOs, with final fields and a `const` constructor, the natural shape. When a
key is missing:

- a required, non-nullable parameter answers `400`;
- a nullable parameter gets `null`;
- an optional parameter gets its default value. A non-nullable one also gets
  it when the key holds `null`.

A public mutable field the constructor does not set is assigned when its key
is present. A `late` field without an initializer is always assigned, so a
missing key answers `400` unless the field is nullable. A class that only
travels out needs no constructor at all.

**Your own `toJson` and `fromJson`.** A class that declares a `toJson()`
method is encoded by calling it, and one with a `fromJson(Map<String, dynamic>
json)` constructor is decoded through it, so classes from `json_serializable`
or `freezed` keep their key names. Such a class may be abstract.

**Errors.** A body that does not fit answers `400` and lists every field that
is missing or has the wrong type, however deep it is nested. See
[Validation](#validation) for the response and for constraints on the values.

**Forms.** `application/x-www-form-urlencoded` and `multipart/form-data`
fields are strings, so a scalar is also read from a string: `"3"` is an
`int`, `"1.5"` a `double`, and `"true"` or a checked checkbox's `"on"` a
`bool`. A blank value for a number, `bool`, `DateTime`, `BigInt` or enum
counts as a missing key, so an empty optional input leaves the field `null`
or at its default. The same DTO serves a JSON body and a form. The uploaded
files of a multipart body need a `MultipartData` parameter next to the
`@Body()` one.

**`Response<T>`.** Return the DTO itself for a `200`, and `Response<T>` when
the route needs a status or headers. A raw `Response` still sends maps, lists
and strings, but it hides the payload type, so no encoder comes from it: a
class that only ever travels in a raw `Response` fails with a
`RatelSerializationException` unless it declares its own `toJson()`. The
encoder is chosen by the exact runtime class, so return the class the
signature declares rather than a subclass.

**Generics.** Each instantiation a signature uses gets its own codec:
`Future<Page<Article>>` generates one for `Page<Article>`, with the `items`
of a `final List<T> items` field encoded as `Article`s.

## Validation

Annotate the fields of a body class with what they accept. There is nothing to
register and no validator to call: a route only runs with input that meets its
constraints.

```dart
final class Address {
  const Address({required this.street});

  @NotBlank()
  final String street;
}

final class CreateUser {
  const CreateUser({
    required this.name,
    required this.email,
    this.age,
    this.address,
    this.tags = const [],
  });

  @NotBlank()
  @Size(max: 80)
  final String name;
  @Email()
  final String email;
  @Min(18)
  final int? age;
  final Address? address;
  @Size(max: 5)
  final List<String> tags;
}

@Controller('/users')
class UserController {
  @Post('/')
  Future<Response<CreateUser>> create(@Body() CreateUser user) async =>
      Response.json(statusCode: 201, data: user);

  @Get('/')
  Future<List<CreateUser>> list(@Param() @Min(1) @Max(100) int? limit) async =>
      const [];
}
```

A bad request answers `400` with every problem at once: missing fields, values
of the wrong type and violated constraints, in the body and in the parameters.
`POST /users` with `{"name":" ","age":"x","address":{},"tags":["a"]}` answers:

```json
{
  "type": "about:blank",
  "title": "Bad Request",
  "status": 400,
  "detail": "Request validation failed",
  "errors": [
    {"field": "name", "rule": "notBlank", "message": "must not be blank"},
    {"field": "email", "rule": "required", "message": "is required"},
    {"field": "age", "rule": "type", "message": "must be an integer"},
    {"field": "address.street", "rule": "required", "message": "is required"}
  ]
}
```

`field` is the path to the value: `address.street` inside a nested class,
`items[2].name` inside a list or a set, `prices["en-US"].amount` under the key
of a map, and the name of the query, path, header or cookie parameter. `rule`
is `required`, `type`, `depth` or the rule of a constraint. A body that cannot
be read at all, such as malformed JSON, has a `detail` and no `errors`.

The size of an answer is limited. A request stops being read after 1000 errors,
or sooner when objects nested hundreds of levels deep keep throwing in their
constructors. An object, a list or a map more than 500 levels down is not read,
and has the rule `depth`. A path over 256 characters keeps only its end, and the
message for an unknown enum value lists the first 20 names.

| Constraint | Checks | Accepts |
| --- | --- | --- |
| `@NotBlank()` | `String` | At least one character that is not white space. |
| `@Size(min: 1, max: 80)` | `String`, `Iterable`, `Map` | A length within the limits. Either one can be left out. |
| `@Min(18)`, `@Max(99.5)` | `num` | The limit itself and anything above or below it. |
| `@Email()` | `String` | What a browser accepts in `<input type="email">`, up to 254 characters, 64 of them before the `@`. |
| `@Matches(r'[a-z]{2}')` | `String` | A value the regular expression matches as a whole. It runs in Unicode mode, so `\p{L}` is any letter and an emoji is one character. |

**Where they go.** On a field, on the constructor parameter that sets it, or on
a `@PathParam`, `@Param`, `@Header` or `@CookieParam` parameter. Inherited
fields, the getters of an implemented interface and primary constructors count
too, and classes nested in a body are checked without any extra annotation. A
constraint skips `null`: whether a field may be missing is what its type says,
so `int? age` with `@Min(18)` is optional, and at least 18 when given. A
default value has to meet the constraints as well, so
`@NotBlank() this.name = ''` still asks for a name.

Ratel calls the unnamed constructor, so that is the one whose parameters may
have constraints, along with any constructor it runs through `this._(...)` or
`super(...)`. Where a `fromJson` of yours builds the object, private and named
constructors count as well, except named factories. A constraint on any other
constructor would never be checked, so it is a build error.

A value with an error inside is never built, so your own constraints on it wait
until the inside is right. `@Size` does not: it counts the items the request
sent, and reports the list or map next to its bad items. For a `Set` only `min`
is checked then, because the items may turn out to be equal.

**Your own message.** Every constraint takes one:
`@Min(18, message: 'must be an adult')`.

**Your own constraint.** Extend `Constraint` with the type it checks and a
`const` constructor, and use it like the others:

```dart
final class Slug extends Constraint<String> {
  const Slug({super.message});

  static final _pattern = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');

  @override
  String get rule => 'slug';

  @override
  String get defaultMessage => 'must be lowercase words joined by dashes';

  @override
  bool isValid(String value) => _pattern.hasMatch(value);
}
```

The type argument is checked when the app is built: `@Slug()` on an `int`, like
`@Email()` on an `int`, `@Size(min: 5, max: 2)` or an invalid regular
expression, is a `file:line` error before the server starts.
`Constraint<Object>` accepts any type. Ratel copies the annotation into the code
it generates, so the class, its constructor and the objects passed to it have
to be public.

**Rules that need more than the value.** Throw a `ValidationException`, and the
answer looks the same:

```dart
if (await users.exists(user.email)) {
  throw const ValidationException([
    FieldError(field: 'email', rule: 'unique', message: 'is already taken'),
  ]);
}
```

**Your own `fromJson`.** The object is built first, then the constraints on its
public fields and getters are checked, and the errors name the Dart field. So
are those of the objects it holds, whether they have a `fromJson` or not: Ratel
follows its fields, its abstract getters and the getters named after a
constructor parameter, through lists, sets and maps, which covers
`json_serializable` and `freezed`. A class that is itself a list or a map is
checked along with its items. Ratel goes by the declared types, so a constraint
that only a subclass declares is not checked. A `late` field that nothing set
counts as `null`, and a getter that throws has nothing to follow.

**Refused values.** When a constructor, a `fromJson` or a getter with a
constraint throws a `TypeError`, a `FormatException` or an `ArgumentError`, the
answer is a `400` as well. A nested class gets `must be a valid Address`, and a
getter the same with its own type. The body itself gets a `detail`, next to the
`errors` found elsewhere in the request.

## Errors

Every error Ratel answers is an
[RFC 9457](https://www.rfc-editor.org/rfc/rfc9457) problem, sent as
`application/problem+json`:

```json
{"type":"about:blank","title":"Not Found","status":404}
```

| Member | Present |
| --- | --- |
| `type`, `title`, `status` | Always. `title` is the reason phrase of the status. |
| `detail` | When the exception carries a message of its own. |
| `errors` | On invalid input (see [Validation](#validation)). |
| `correlationId` | On an unexpected `500`. |

Throwing an `HttpStatusException` — `BadRequestException`, `NotFoundException`,
`ForbiddenException` and the rest — answers with that status, and
`throw const NotFoundException('No such order')` puts the message in `detail`.
Any other error is logged with a correlation id and answered with a generic
`500`, so internal detail never reaches the client. By default the same id is
printed with the error and its stack trace on the server's stderr (see
[Logging](#logging)).

`onError` maps those unexpected errors onto a response of your own, which is
where a domain exception becomes an HTTP status. The error is still logged
first, and a hook that throws falls back to the generic `500`. Ratel sends the
response as it is, so it takes any format, this one included:

```dart
final server = RatelServer(
  port: 8080,
  onError: (error, stackTrace, ctx) => error is PaymentDeclined
      ? Response(
          statusCode: 402,
          contentType: 'application/problem+json',
          headers: const {},
          data: {
            'title': 'Payment Required',
            'status': 402,
            'detail': error.reason,
          },
        )
      : Response(statusCode: 500),
);
```

## Authentication

Mark a controller or method `@Protected` and pass a `jwtKey` to the server.
Protected routes require an `Authorization: Bearer <token>` header. `@Public`
opts a single route out of a protected controller.

```dart
@Controller()
@Protected()
class AccountController {
  @Get('/me')
  Future<Response> me() async => Response.json(data: {});

  @Public()
  @Get('/health')
  Future<Response> health() async => Response.json(data: {});
}

final server = RatelServer(port: 8080, jwtKey: 'your-secret');
```

Protection is denied by default. A server without a `jwtKey` refuses to start
while any route or socket is `@Protected`, and the error lists them
(`GET /me, socket /chat`). When something in front of the server already
authenticates, such as a gateway, pass `allowUnauthenticated: true` to serve
them without a token; the server logs a warning listing them. An app that checks
`@Protected` routes with its own middleware, such as `JwtAuthMiddleware.create`
with a custom `rolesClaim` or a `JwtValidator` with an issuer and audience,
also passes `allowUnauthenticated: true`. Its `@Protected` sockets are then not
checked, because upgrades skip the middleware chain.

```dart
final server = RatelServer(port: 8080, allowUnauthenticated: true);
```

## Middleware

Cross-cutting concerns are composable middleware. Register global middleware on
the server; the JWT auth middleware is appended automatically when `jwtKey` is
set. Built-in middleware comes from `CorsMiddleware.create`,
`SecurityHeadersMiddleware.create`, `RateLimitMiddleware.create` and
`StaticFilesMiddleware.create`.

```dart
final server = RatelServer(
  port: 8080,
  jwtKey: 'your-secret',
  middlewares: [CorsMiddleware.create(), SecurityHeadersMiddleware.create()],
  onStartup: () async => print('starting'),
  onShutdown: () async => print('bye'),
);
```

A middleware's `next()` always resolves to a response. When a handler, argument
binding, the JWT middleware or an inner middleware throws, the error is turned
into its response at that point, so outer middleware still decorate it: a `401`,
`400`, `404`, `405` or `500` carries the CORS and security headers too.

Role-based access uses `@Protected(roles: ['admin'])`; the caller's `roles` JWT
claim is checked, returning 403 when the role is missing.

## WebSockets

`@Socket` binds a method to WebSocket upgrades on a path. The method receives
the upgraded socket, and the `RequestContext` if it asks for one. Socket paths
match exactly, and upgrades do not run the middleware chain. A `@Protected`
socket checks the bearer token and roles like a route before it upgrades, and
the claims are on its `RequestContext`.

```dart
@Controller()
class ChatController {
  @Socket('/ws')
  Future<void> chat(WebSocket socket) async {
    socket.listen((message) => socket.add('echo: $message'));
  }
}
```

## API documentation

`OpenApiSpec.build` turns the registered routes into an OpenAPI 3 document. The
generator resolved each handler's inputs at build time, so the spec needs no
reflection and stays in step with the code.

```dart
@Get('/openapi.json')
Future<Response> spec(RequestContext ctx) async =>
    Response.json(
      data: OpenApiSpec.build(ctx.registry.routes, title: 'Orders'),
    );
```

## Scaling across cores

A Dart isolate uses one core. `RatelCluster.run` runs the application's
startup on one isolate per core, and `shared: true` lets every one of them bind
the same port, with the OS spreading connections across them.

```dart
Future<void> main() => RatelCluster.run(AppServer.start);

abstract final class AppServer {
  static void start(List<String> args) {
    RatelServer(port: 8080, shared: true).startServer();
  }
}
```

Isolates share no memory, so the entry point does the whole startup, bindings
and server included, on each one. The routes follow on their own: the cluster
hands every isolate the route manifest the CLI installed.

Files on disk are served by `StaticFilesMiddleware.create`, which falls through to the router
when no file matches and refuses paths that escape the directory.

```dart
final server = RatelServer(
  port: 8080,
  middlewares: [
    StaticFilesMiddleware.create(directory: 'public', urlPrefix: '/assets'),
  ],
);
```

## Configuration

`RatelServer` takes its whole configuration in the constructor:

| Parameter | Default | Meaning |
| --- | --- | --- |
| `port` | `8080` | Port to bind. `0` lets the OS pick a free one; read it back from `boundPort`. |
| `jwtKey` | none | HMAC secret that turns on JWT auth; an empty key throws `ArgumentError`. Without it the server refuses to start while a route or socket is `@Protected`. |
| `allowUnauthenticated` | `false` | Starts without `jwtKey` anyway and serves `@Protected` routes and sockets without a token, for apps behind an authenticating gateway. |
| `securityContext` | none | Serves over TLS. With `jwtKey` set and no TLS, a warning is logged because bearer tokens would travel in cleartext. |
| `middlewares` | `[]` | Run in order around every request. The JWT middleware is appended after them. |
| `bindings` | none | Dependency registrations, run once when the server is constructed. |
| `onStartup` | none | Runs before the port is bound. A throw aborts `startServer`. |
| `onShutdown` | none | Runs during `stop()`, after the socket is closed. |
| `onError` | none | Maps an unhandled error to a response (see [Errors](#errors)). |
| `gzip` | `true` | Compresses responses for clients that send `Accept-Encoding: gzip`. |
| `idleTimeout` | `dart:io` default | Keep-alive idle timeout. |
| `shared` | `false` | Binds the port shared, for `RatelCluster.run`. |
| `logToConsole` | `true` | Prints the `ratel` logger's records to stdout and stderr. Pass `false` when the app attaches its own handler (see [Logging](#logging)). |
| `maxRequestBodyBytes` | 1 MiB | Larger bodies are answered with `413`. |
| `maxBodyDrainBytes` | 1 MiB | How much of an oversized body, or of a malformed multipart body, is read and discarded so the `413` or `400` still reaches the client. |

## Dependency injection

Ask for what a class needs in its constructor. Ratel builds every controller,
and every class of your project that a controller needs, directly or through
other classes, with no annotation and nothing to register:

```dart
class UserRepository extends RatelRepository<User, int> {
  UserRepository(super.driver);
}

class UserService {
  const UserService(this.users, {this.clock = const Clock()});

  final UserRepository users;
  final Clock clock;
}

@Controller('/users')
class UserController {
  UserController(this.service);

  final UserService service;
}
```

Each of these classes is built once, when it is first needed, and shared: two
controllers that take a `UserService` get the same one.

### What to register

Register only what your app creates itself: connections, configuration and the
implementation of an interface. Do it in a `Bindings` subclass and pass it to
the server:

```dart
class AppBindings extends Bindings {
  AppBindings(this.driver);

  final RatelDriver driver;

  @override
  void dependencies() {
    Injector().put<RatelDriver>(() => driver);
    Injector().put<Mailer>(() => SmtpMailer(Injector().get<UserService>()));
  }
}

final server = RatelServer(port: 8080, bindings: AppBindings(driver));
```

Ratel cannot build an abstract, generic or private class, an enum, a class
without a public unnamed constructor, or anything from another package or the
SDK. A factory is lazy as well and runs once. It can ask `Injector().get<T>()` for
anything you registered and for any class of your project that Ratel can build:
the `ratel` CLI also generates the classes that such a call names in `lib/` or
next to the entrypoint, so `SmtpMailer` above may need a class that no controller
takes. `Injector().contains<T>()` answers only for what is registered, not for a
class that Ratel could build.

For each constructor parameter, the first of these that applies is used:

1. What you registered for its type. If nothing is registered for the exact
   type and one registered type is a subtype of it, that one is used, so
   `Injector().put(() => PostgresDriver(...))` also serves a `RatelDriver`
   parameter. Several matching subtypes are an error. A parameter typed `Object`
   or `dynamic` matches only a registration of exactly that type. A factory whose
   type is nullable, such as `put<Cache?>(() => cache)`, answers a nullable
   parameter, and its `null` gives way to a default value. A parameter that
   accepts neither is an error at startup.
2. Its default value, or `null`, when the parameter is optional.
   `{Retry retry = const Retry(5)}` keeps 5 until a `Retry` is registered, and
   `{Cache? cache}` stays `null` until a `Cache` is.
3. The class, built by Ratel.
4. `null`, when the parameter is nullable.

A required nullable parameter still gets the class whenever Ratel can build it,
so what that class needs has to be registered. Register `null` to go without it:
`Injector().put<Cache?>(() => null)`.

A plain value is a `String`, `bool`, `int`, `double`, `num`, `BigInt`,
`DateTime`, `Duration` or `Uri`. An optional parameter never gets a registered
one, so `{String title = 'Users'}` keeps its title when you register a connection
string. For a class that requires one, such as `Retry(this.times)`, register the
class and not the `int`, which would reach every required `int` parameter of your
services.

A default value that generated code cannot repeat, such as one with a private
constructor, always applies: the parameter is left out of the call, so a
registration does not reach it.

### Errors at startup

`startServer` checks all of this after `onStartup` and before it binds the
port, without building anything. It throws one `StateError` that lists
everything missing:

```
UserController -> UserService -> UserRepository needs RatelDriver, which is not registered. Register it in Bindings.dependencies() with Injector().put<RatelDriver>(() => ...).
```

What a factory of yours asks `Injector().get` for is only known when it runs, so
a type missing there fails the first request that needs it, with the same
message.

Classes that need each other to be built are reported by the `ratel` CLI before
the app starts. Break the loop by making one of the parameters nullable, which
leaves it `null`, or by registering one of the classes with a factory of your
own.

### Replacing a dependency in a test

A registration beats the class Ratel would build, so a test registers a fake
and leaves the rest alone. Dart lets no other library implement a `final` class,
so declare a class you want to replace without that modifier. Start each test
with an injector of its own:

```dart
setUp(() => Injector.ambient = Injector.scoped());

test('lists users', () async {
  Injector().put<UserRepository>(() => FakeUserRepository());
  final server = RatelServer(port: 0);
  await server.startServer();
  addTearDown(() => server.stop(force: true));
});
```

The last registration of a type wins. When the server gets `bindings` that
register the same type, register the fake after the server is constructed. An
instance keeps what it was built with, so register the fake before anything asks
for a class that uses it.

### Lifetime

- Every start builds anew. `onStartup`, the requests and `onShutdown` of one run
  get the same instances, so `onShutdown` closes what `onStartup` opened, also
  after a start that failed.
- What `Bindings` registers, and every class Ratel builds, belongs to the servers
  that use it. Code outside the servers still gets it from `Injector()` while the
  last of them stops and after that, until another server is created or started.
  Requests that are still running even then finish with the instances of their
  run.
- A server that you create and never start keeps what it registered and built in
  memory. Call `stop()` on it when you no longer need it, which also runs
  `onShutdown`.
- What you register with `Injector().put` outside any `Bindings` stays. Its
  instance outlives the servers too, unless its factory used something that
  belongs to one. When such an instance listens to a stream or runs a timer,
  `Injector()` in there gives it what the newest running server gets.
- Registering a type again replaces the instance of that type only. Whatever was
  built from the old one keeps it, and the next server builds with the new one.

A server builds from the injector that is ambient when it starts. `Injector()` is
that injector in everything the server runs: constructors, factories, handlers,
middlewares, `onStartup` and `onShutdown`. Everywhere else it is the ambient one.

Servers that run at the same time can share an injector. Each one uses what its
own `Bindings` registered and what was registered outside any `Bindings`, and
turns to the `Bindings` of another server only for a type it has no registration
for. Code outside the servers gets the same as the newest server that is not
stopped, or as the last one that stopped when none is left.

Two servers with the same `Bindings` class get an instance each: each has to open
its own connection, and what one keeps in memory is not there in the other. To
share an instance, for example between an HTTP and an HTTPS port, create it
before the servers and pass it to both, as in `AppBindings(driver)`.

## Database

Ratel has no database layer of its own, the way NestJS has none: open whatever
client you use in `onStartup`, close it in `onShutdown`, and register it in
`Bindings`. Everything that takes it in a constructor is built from there. With
[`package:postgres`](https://pub.dev/packages/postgres) directly:

```dart
import 'dart:io';

import 'package:postgres/postgres.dart';
import 'package:ratel/ratel.dart';

@Controller()
class UserController {
  UserController(this.pool);

  final Pool pool;

  @Get('/users/:id')
  Future<Response> byId(@PathParam('id') int id) async {
    final result = await pool.execute(
      Sql.named('SELECT id, name FROM users WHERE id = @id'),
      parameters: {'id': id},
    );
    if (result.isEmpty) throw const NotFoundException();
    return Response.json(data: result.first.toColumnMap());
  }
}

class AppBindings extends Bindings {
  AppBindings(this.pool);

  final Pool pool;

  @override
  void dependencies() => Injector().put<Pool>(() => pool);
}

Future<void> main() async {
  final pool = Pool.withUrl(Platform.environment['DATABASE_URL']!);
  final server = RatelServer(
    port: 8080,
    bindings: AppBindings(pool),
    onShutdown: pool.close,
  );
  await server.startServer();
}
```

Under `RatelCluster.run`, each isolate builds its own client inside the entry
function.

For repositories, migrations and a query builder, add
[`ratel_orm`](https://github.com/Ratel-Dart/ratel_orm), which works with or
without Ratel. Mark a class `@Entity()` and give it a repository; the `ratel`
CLI generates the row mapping when it runs, builds or tests the app:

```dart
import 'package:ratel/ratel.dart';
import 'package:ratel_orm/ratel_orm.dart';

@Entity(table: 'users')
final class User {
  const User({this.id, required this.name});

  @Id()
  final int? id;
  final String name;
}

class UserRepository extends RatelRepository<User, int> {
  UserRepository(super.driver);
}

@Controller('/users')
class UserController {
  UserController(this.users);

  final UserRepository users;

  @Get('/:id')
  Future<User> byId(@PathParam('id') int id) async =>
      await users.findById(id) ?? (throw const NotFoundException());
}
```

The driver is all there is to register:

```dart
class AppBindings extends Bindings {
  AppBindings(this.driver);

  final RatelDriver driver;

  @override
  void dependencies() => Injector().put<RatelDriver>(() => driver);
}

Future<void> main() async {
  final driver = PostgresDriver.fromEnv();
  final server = RatelServer(
    bindings: AppBindings(driver),
    onStartup: driver.open,
    onShutdown: driver.close,
  );
  await server.startServer();
}
```

`PostgresDriver` comes from `package:ratel_orm/postgres.dart` and `SqliteDriver`
from `package:ratel_orm/sqlite.dart`. Every `RatelCluster.run` isolate gets the
entity mapping along with the routes. The ORM's README covers columns, naming
and migrations.

With `ratel_orm` 0.3.0-dev.1 or later, entities can hold other entities, loaded
only when a query asks for them:

```dart
@Entity(table: 'articles')
final class Article {
  const Article({this.id, required this.authorId, this.author});

  @Id()
  final int? id;
  final int authorId;
  @ManyToOne()
  final User? author;
}

final class ArticleRepository extends RatelRepository<Article, int> {
  ArticleRepository(super.driver);
}

@Controller('/articles')
class ArticleController {
  ArticleController(this.articles);

  final ArticleRepository articles;

  @Get('/')
  Future<List<Article>> list() => articles.findAll(include: {'author'});
}
```

Each relation costs one extra query per 999 distinct keys, not one per row. The
JSON nests the author, which is `null` without the `include`, and a misspelled
path is a `file:line` error before the server starts.

Migrating from `RatelDatabase`? See
[`doc/migration-2.0-database.md`](doc/migration-2.0-database.md).

## Logging

Ratel logs through the [`logging`](https://pub.dev/packages/logging) package,
under the `ratel` logger. By default `RatelServer` prints those records to the
console: one line with the UTC time, the level, the logger name and the
message, followed by the error and its stack trace when the record has one.
`WARNING` and above go to stderr, the rest to stdout. The correlation id of a
`500` therefore leads to the failure in the server output:

```text
2026-09-24T10:15:30.123456Z SEVERE ratel: Unhandled error [m1q2w3e4-0] GET /boom
Bad state: kaboom
#0      BoomController.boom (package:my_api/controllers/boom_controller.dart:9:5)
...
```

The handler is attached once per isolate, when the first server with
`logToConsole` on starts, and prints `INFO` and above unless
`Logger.root.level` says otherwise. The handler never throws: an error whose
`toString` throws prints as `Instance of 'TheType'`, and a stdout or stderr
that is closed, bound to another stream or no longer read, such as a pipe the
parent process closed, drops the output instead of ending the process.
Records still reach `Logger.root`, so an app that attaches its own handler
passes `logToConsole: false`, or every record prints twice:

```dart
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:ratel/ratel.dart';

Future<void> main() async {
  Logger.root.level = Level.INFO;
  Logger.root.onRecord.listen((record) {
    final sink = record.level >= Level.WARNING ? stderr : stdout;
    sink.writeln('${record.time} ${record.level.name} ${record.loggerName}: '
        '${record.message}');
    if (record.error != null) sink.writeln(record.error);
    if (record.stackTrace != null) sink.writeln(record.stackTrace);
  });

  final server = RatelServer(port: 8080, logToConsole: false);
  await server.startServer();
}
```

## License

[MIT](LICENSE)
