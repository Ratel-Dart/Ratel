<h1 align="center">Ratel</h1>

<p align="center">
    <img
    align="center"
    height="200"
    src="./packages/ratel/assets/Ratel.png"/>
</p>

<p align="center">
  A lightweight, annotation-driven backend framework for Dart — and the
  packages built around it.
</p>

> **Status:** the `2.0.0-dev` line is an active hardening effort. APIs are
> changing. For the stable API use `ratel` `1.0.3`.

## Packages

| Package | Version | What it is |
|---|---|---|
| [`ratel`](packages/ratel) | `2.0.0-dev.8` | The HTTP framework: routing, DI, JWT and middleware. It has no database layer. |
| [`ratel_cli`](packages/ratel_cli) | `2.0.0-dev.8` | The `ratel` command: `create`, `dev`, `build` and `test`. It discovers controllers and `@Entity` classes with the Dart analyzer and keeps the route and entity manifests under `.dart_tool/`, for `ratel` apps, `ratel_orm`-only projects and both together. Installed globally, released in lockstep with `ratel`. |
| [`ratel_orm`](https://github.com/Ratel-Dart/ratel_orm) | `0.3.0-dev.1` | Lives in its own repository. The driver contract, the Postgres and SQLite drivers, `@Entity` mapping, relations, repositories, a query builder, dialects and migrations. It does not depend on `ratel`. |

The framework and the ORM are independent projects, like NestJS and Prisma, and
live in separate repositories. An HTTP app can talk to its database through any
client, and a plain Dart program can use `ratel_orm` without pulling in an HTTP
framework. Used together, the server's startup and shutdown hooks open and close
the driver, and Ratel builds the repositories, services and controllers that need
it from their constructors.

## Quick start

```sh
dart pub global activate ratel_cli
ratel create my_api
cd my_api
ratel dev
```

See [`packages/ratel/README.md`](packages/ratel/README.md) for routing,
authentication, middleware and database usage.

## Working on this repository

The packages form a single [pub workspace](https://dart.dev/tools/pub/workspaces),
so one resolve covers all of them and they see each other without path
dependencies:

Nothing is generated into the source tree, so a fresh clone analyzes and tests
right after `dart pub get` at the root:

```sh
dart pub get
dart analyze
(cd packages/ratel && dart test)
(cd packages/ratel_cli && dart test)
```

The `ratel_cli` tests include end-to-end runs tagged `e2e`: they compile the
CLI, scaffold an app, build it and drive `ratel dev`. Skip them with
`dart test -x e2e`. Requires the Dart SDK `3.6.0` or newer.

The fixture apps `kitchen_sink` and `broken_app` under
`packages/ratel_cli/test/fixtures` are workspace members, so they resolve with
everything else. The ORM fixtures `orm_only`, `orm_app` and `broken_orm` are
not: the tests tagged `orm` copy each one to a temporary directory and run
`dart pub get` there, which fetches `ratel_orm` from GitHub at the tag the
fixture pins. They also need a system SQLite that supports `RETURNING`
(3.35 or newer; on Debian and Ubuntu, `libsqlite3-dev`). Skip them with
`dart test -x orm`, as the Windows CI job does. To test against a local
checkout of `ratel_orm` instead of the pinned tag, point `RATEL_ORM_PATH` at
it, for example at a clone next to this repository:

```sh
(cd packages/ratel_cli && RATEL_ORM_PATH=../../../ratel_orm dart test)
```

CI compiles the example to a native binary, so anything that breaks ahead-of-time compilation fails there rather
than in a user's deployment.

`tool/hygiene` holds the code rules to a check CI runs. The rules: no comments
in code or configuration, one declaration per file, named after it, no
top-level functions or variables other than `main`, and in a library package
only export-only barrels directly under `lib/`:

```sh
dart run tool/hygiene/bin/check.dart packages/ratel_cli
```

The code carries no comments of any kind. Explanations belong in these READMEs,
in the CHANGELOGs and in pull request descriptions.

## License

[MIT](LICENSE)
