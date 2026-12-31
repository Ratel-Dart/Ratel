<h1 align="center">Ratel CLI</h1>

The `ratel` command for [Ratel](https://github.com/Ratel-Dart/Ratel)
applications and for projects that store `@Entity` classes with
[ratel_orm](https://github.com/Ratel-Dart/ratel_orm). Install it once:

```sh
dart pub global activate ratel_cli
```

| Command | What it does |
| --- | --- |
| `ratel create <name>` | Scaffold a new application. |
| `ratel dev [entrypoint] [-- args]` | Run the app and restart it on every change. Arguments after `--` reach the app's `main`. |
| `ratel build [entrypoint]` | Compile a native binary into `build/`. |
| `ratel test [paths] [-- args]` | Run the tests with the routes and entities wired. Arguments after `--` go to `dart test`. |

The entrypoint defaults to `bin/server.dart`, or the only file in `bin/`.

## How it works

The CLI reads the app with the Dart analyzer. It finds every `@Controller`
class in `lib/` and next to the entrypoint, then follows the `@Body()`
parameter types and the return types of its routes, through `Future`,
`Response<T>` and collections, to the classes that travel as JSON, and on
through their fields. It checks all of them and writes a route manifest, with
a typed JSON codec for each of those classes, plus an entry that installs it
into `.dart_tool/ratel/`. Constraints such as `@NotBlank()` or one of the app's
own are copied into the codecs and routes as `const` expressions, so validation
needs no reflection either. That entry is what actually runs, so the app's own
code never imports anything generated, and no build_runner, annotation or
extra dependency is needed. `ratel test` runs each test file through a wrapper
that installs the same manifest first, keeping the file's own tags and
settings; a test that calls a controller directly also runs with plain
`dart test`.

Mistakes surface as `file:line` diagnostics before anything starts, and a
JSON diagnostic names the path that reaches the problem, such as
`ItemsController.create -> Item.tags -> Tag.meta`. During `ratel dev` the
previous server keeps running until the errors are fixed, and the server stops
whenever the CLI does, even if the CLI is killed.

## Constructor injection

For every controller whose constructor takes parameters, the CLI follows the
types of the required ones to the classes of this project, in `lib/` or next to
the entrypoint, and writes a `ProviderDefinition` for each class it reaches: a
typed function that calls the constructor, and the list of what it takes. It does
the same for a class that an `Injector().get` call or tear-off in those folders
names, with or without a controller, so a factory written by hand can ask for a
class that no controller takes. A `contains` call asks for nothing to be built. An
app adds no annotation and registers only what the CLI cannot build. The
[`ratel` README](https://github.com/Ratel-Dart/Ratel/tree/main/packages/ratel#dependency-injection)
covers which value a parameter gets.

- Positional, named, `this.`, `super.` and primary-constructor parameters all
  work.
- An abstract, generic or private class, an enum, a mixin, a class without a
  public unnamed constructor, and a class whose constructor requires a type
  generated code cannot name, such as a private one, are not built. The manifest
  records why when a required parameter takes that class, and the startup error
  repeats it when nothing is registered for it. Classes of other packages and of
  the SDK are never built.
- An optional parameter is not followed, because it gets only what is registered.
- Default values are copied into the manifest. One that cannot be copied or read,
  such as a private one, a function, or one declared by the constructor that a
  factory redirects to, is left to the constructor: the parameter is omitted,
  along with the optional positional parameters after it, so a registration for
  its type is not used.
- A nullable parameter whose type generated code cannot name, such as a private
  class, stays `null` whatever is registered. A public `typedef` for the type
  gives it a name.
- Conditional imports on `dart.library.*` and default values are resolved as the
  Dart VM will resolve them: `dart.library.io` is true, and
  `bool.fromEnvironment('dart.vm.product')` is true for `ratel build` only. Dart
  itself never applies an import or export condition on `dart.vm.*`, so the CLI
  reports one as `ratel_import_condition`.
- A controller without constructor parameters generates the same code as before.

Classes whose required parameters need each other are reported as
`ratel_dependency_cycle`, with the loop. A loop through a nullable or an optional
parameter is fine, because that parameter is `null` or keeps its default value.
A class that the project registers with `Injector().put`, in any file, is not
followed, because the registration breaks the loop. When `put` is passed around
as a function without a type, the CLI cannot tell what it registers and reports
no loop. If the registration is missing at run time, `startServer` reports the
loop instead.

## Entities

When the project depends on `ratel_orm`, the CLI also finds every `@Entity`
class in `lib/` and next to the entrypoint and writes an entity manifest,
`.dart_tool/ratel/<mode>/ratel_entity_manifest.dart`. It holds one
`EntityDefinition` per entity, with the table and column names and a typed
`fromRow` and `toRow` that construct the entity and read it back. The entry
installs it with `RatelOrmRuntime.install` before `main` runs, and each
`ratel test` wrapper does the same, so a `RatelRepository<T, ID>` maps its rows
without reflection or hand-written mappers.

The CLI applies the ORM's rules and reports every break of them:

- Every public instance field is a column unless it is marked `@Transient()`
  or is a [relation](#relations), inherited fields and primary-constructor
  fields included. Getters never are.
- An entity has exactly one `@Id()` field.
- A column is an `int`, `double`, `num`, `String`, `bool`, `DateTime`,
  `Uint8List`, `List<int>` or an enum, each possibly nullable. `toRow` turns a
  `List<int>` into a `Uint8List`, so every driver stores it as bytes, keeping
  the low eight bits of each element.
- A column is named by `@Column(name:)` or else by the snake_case of its field
  (`createdAt` is `created_at`), and a table by `@Entity(table:)` or else by
  the snake_case of the class, as `ratel_orm` names them at run time. No name
  is empty, and no two columns of an entity share a name. Two entities that
  map to the same table get a warning.
- A private field is not stored, so `@Column()` or `@Id()` on one is an error.
  A redundant `@Transient()` on a getter, a setter or a static member of an
  entity is accepted.
- The row is turned back into an entity through its public unnamed
  constructor. Every column must be a parameter of it or a mutable field.
- A `RatelRepository<T, ID>` stores an `@Entity` of this project, and `ID` is
  the type of its `@Id()` field.

### Relations

With `ratel_orm` 0.3.0-dev.1 or later, a field marked `@ManyToOne()` or
`@OneToMany()` holds other entities. It is not a column: the CLI writes a
`RelationDefinition` for it, reads it in `fromRow` and leaves it out of
`toRow`. An entity without relations generates the same code as before, so an
app on an older `ratel_orm` is not affected.

```dart
@Entity(table: 'articles')
final class Article {
  const Article({
    this.id,
    required this.title,
    required this.authorId,
    this.author,
    this.comments,
  });

  @Id()
  final int? id;
  final String title;
  final int authorId;
  @ManyToOne()
  final User? author;
  @OneToMany()
  final List<Comment>? comments;
}
```

| Relation | Foreign key | Type of the field |
| --- | --- | --- |
| `@ManyToOne(field: 'writerId')` | A column field of this entity, by default the relation's name plus `Id` (`authorId`). | A nullable `@Entity` of this project. |
| `@OneToMany(mappedBy: 'postId')` | A column field of the other entity, by default this class's name plus `Id` (`articleId`). | A `List` of an `@Entity` of this project, nullable to tell "not loaded" from "empty". |

The foreign key has the type of the id it points at, nullable or not. Like a
column, a relation is a constructor parameter or a mutable field.

The CLI also reads the `include` of every `findAll`, `findById` and `find`
called on a `RatelRepository` in `lib/` and next to the entrypoint. A string
literal that names no relation, such as `include: {'autor'}` or
`include: {'comments.autor'}`, is an error that lists the relations the entity
has. A path built at run time, or kept in a constant, is checked by `ratel_orm`
when the query runs.

A route may return an entity with relations. A relation that was not loaded is
`null` in the JSON, or `[]` for a non-nullable `List`, and a loaded one is
nested. Entities that point at each other are fine: the ORM loads only as deep
as the `include` path says, so the JSON stops there too.

### Isolates and plain dart

With `ratel` in the project too, the route manifest lists a hook in
`isolateSetup` that installs the entity manifest, so every isolate that
`RatelCluster.run` starts maps entities as well. `ratel` itself knows nothing
about the ORM.

Plain `dart run`, `dart compile exe` and `dart test` skip generation, so the
first repository they construct fails with a message that points back to the
CLI.

## Projects without ratel

A project that depends on `ratel_orm` and not on `ratel`, such as a CLI tool, a
worker or a migration script, uses the same commands. `ratel dev` runs the
entrypoint again after every change, and when the script finishes, it waits
for the next one. `ratel build` compiles it and `ratel test` runs its tests
with the entity manifest installed. The CLI looks for no controllers there
and writes no route manifest.

A project with neither package gets:
`This project depends on neither ratel nor ratel_orm. Run: dart pub add ratel
(HTTP) or dart pub add ratel_orm (database).`

## Runtime contracts

Before it generates anything, the CLI reads two constants through the
analyzer and stops with a message when they are not the ones it generates
for:

| Package | Constant | Contract |
| --- | --- | --- |
| `ratel` | `RatelRuntime.contract` in `package:ratel/runtime.dart` | 1 |
| `ratel_orm` | `RatelOrmRuntime.contract` in `package:ratel_orm/runtime.dart` | 1 |

`ratel --version` prints both. A `ratel_orm` that has no
`package:ratel_orm/runtime.dart` predates generated mappers: next to `ratel`
the CLI generates no entities for it, and on its own it asks for
`dart pub upgrade ratel_orm`. The CLI never depends on either package; it
recognises their annotations and classes by package and name.

## Diagnostics

| Code | Meaning |
| --- | --- |
| `ratel_missing_controller` | A route annotation sits on a class without `@Controller`. |
| `ratel_private_class` | A controller, a class that travels as JSON, a class with constraints inside a `fromJson` body, or an entity is private. |
| `ratel_abstract_controller` | A `@Controller` class is abstract. |
| `ratel_generic_controller` | A `@Controller` class has type parameters. |
| `ratel_private_route_method` | A route method is private. |
| `ratel_static_route` | A route method is static. |
| `ratel_unbound_parameter` | A route parameter has no binding annotation. |
| `ratel_unknown_path_param` | A `@PathParam` names no `:segment` of its path. |
| `ratel_parameter_unsupported_type` | A `@PathParam`, `@Param`, `@Header` or `@CookieParam` parameter has a type that no text can become, such as a list, a class or a generic enum, or a private type that generated code cannot name. |
| `ratel_body_not_class` | A `@Body()` parameter is not a class, for example `int` or `Map`. |
| `ratel_dto_not_constructible` | A class decoded from JSON has no public unnamed constructor that sets its fields, or an optional parameter has no usable default. |
| `ratel_dto_abstract` | An abstract or sealed class without its own `toJson()` or `fromJson` travels as JSON. |
| `ratel_dto_unsupported_type` | A field has a type with no JSON form, such as a record, a function, a stream, or a generic class nested in itself with growing type arguments. |
| `ratel_constraint_unsupported_type` | A constraint sits on a type it cannot check, such as `@Email` on an `int` or `@Min` on a `String`. The type argument of `Constraint<T>` says what a constraint of your own checks. |
| `ratel_constraint_invalid_argument` | No value can meet a constraint: `@Size(min: 5, max: 2)`, a negative size, or a `@Matches` pattern that is not a valid regular expression in Unicode mode, which refuses needless escapes such as `\@`. |
| `ratel_constraint_not_copyable` | Generated code cannot repeat a constraint, because its class or constructor is private, or an argument is a private enum value or something like a function. |
| `ratel_constraint_misplaced` | Nothing would check a constraint where it sits: on a class, a `@Body()`, context or socket parameter, a member that is not decoded, such as a computed getter or a private field, or a parameter of a constructor Ratel does not check, such as a named factory. |
| `ratel_dependency_cycle` | Classes that Ratel would build need each other in their constructors, so none can be built first. Make one of the parameters nullable, or register one of the classes in `Bindings`. |
| `ratel_import_condition` | An import or export depends on a `dart.vm.*` variable, a condition that Dart never applies. Read the variable with `bool.fromEnvironment` in the code instead. |
| `ratel_entity_abstract` | An `@Entity` class is abstract or sealed. |
| `ratel_entity_generic` | An `@Entity` class has type parameters. |
| `ratel_entity_no_id` | An entity has no `@Id()` field. |
| `ratel_entity_multiple_ids` | An entity marks more than one field with `@Id()`. |
| `ratel_entity_not_constructible` | An entity has no public unnamed constructor that takes its columns and relations, or a parameter it skips has a default that cannot be copied. |
| `ratel_entity_unsettable_field` | A final column or relation is not a constructor parameter. Add it to the constructor, or mark a column `@Transient()`. |
| `ratel_entity_unsupported_type` | A column has a type no column can hold. Change the type, mark a field that holds entities `@ManyToOne()` or `@OneToMany()`, or mark the field `@Transient()`. |
| `ratel_entity_private_field` | A private field of an entity is not stored (a warning), or a private field is marked `@Column()`, `@Id()`, `@ManyToOne()` or `@OneToMany()` (an error). |
| `ratel_entity_empty_name` | `@Entity(table: '')` or `@Column(name: '')`. |
| `ratel_entity_column_clash` | Two fields of an entity map to the same column name. |
| `ratel_entity_table_clash` | Two entities map to the same table (a warning). |
| `ratel_entity_relation_type` | A relation points at something that is not an `@Entity` of this project, a `@ManyToOne` field is a `List` or not nullable, a `@OneToMany` field is not a `List` of entities, or the constructor parameter of a relation cannot take it. |
| `ratel_entity_relation_key` | The foreign key of a relation is empty, is not a column field of the entity that should hold it, is itself a relation, or has another type than the id it points at. Add the field, or name the right one with `@ManyToOne(field:)` or `@OneToMany(mappedBy:)`. |
| `ratel_orm_annotation_misplaced` | `@Column`, `@Id`, `@Transient`, `@ManyToOne` or `@OneToMany` outside an entity's fields, any of them but `@Transient` on a getter, setter or static field, `@Id` together with `@Transient`, a relation that is also marked as a column, an id, `@Transient` or the other kind of relation, or `@Entity` on something that is not a class. |
| `ratel_repository_not_entity` | A `RatelRepository<T, ID>` stores a `T` that is not an `@Entity` of this project. |
| `ratel_repository_id_mismatch` | The `ID` of a `RatelRepository<T, ID>` is not the type of the entity's `@Id()` field. |
| `ratel_repository_unknown_include` | A string in the `include` of `findAll`, `findById` or `find` names no relation of the entity. |
| `ratel_missing_main` | The entrypoint declares no `main`. |
| `ratel_unsupported_main` | The entrypoint's `main` takes more than one parameter. |
| `ratel_no_controllers` | A project with `ratel` has no `@Controller` class (a warning). |

Compile errors are reported with the analyzer's own codes. A `RatelRepository`
with a single type argument, from before entities were mapped, gets a hint
that it now takes `<T, ID>`.

The CLI lives in its own package so the tooling it needs never enters an
application's dependency graph. It is released in lockstep with `ratel`: use the
`ratel_cli` version that matches the `ratel` version your app resolves.

## Status

Early development (`2.0.0-dev`).
