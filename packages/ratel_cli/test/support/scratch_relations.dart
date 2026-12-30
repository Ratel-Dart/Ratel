abstract final class ScratchRelations {
  static const ormStub = {
    'lib/ratel_orm.dart': '''
import 'src/query.dart';

export 'src/annotations.dart';
export 'src/query.dart';

abstract class RatelRepository<T extends Object, ID extends Object> {
  RatelRepository(this.driver);

  final Object driver;

  Future<List<T>> findAll({Set<String> include = const {}}) async => [];

  Future<T?> findById(ID id, {Set<String> include = const {}}) async => null;

  Future<List<T>> find(Query query, {Set<String> include = const {}}) async =>
      [];
}
''',
    'lib/src/query.dart': '''
class Query {
  const Query();
}
''',
    'lib/src/annotations.dart': '''
class Entity {
  const Entity({this.table});

  final String? table;
}

class Column {
  const Column({this.name});

  final String? name;
}

class Id {
  const Id();
}

class Transient {
  const Transient();
}

class ManyToOne {
  const ManyToOne({this.field});

  final String? field;
}

class OneToMany {
  const OneToMany({this.mappedBy});

  final String? mappedBy;
}
''',
    'lib/runtime.dart': '''
abstract final class RatelOrmRuntime {
  static const int contract = 1;

  static void install(EntityManifest manifest) {}
}

final class EntityManifest {
  const EntityManifest({this.entities = const []});

  final List<EntityDefinition<Object>> entities;
}

final class EntityDefinition<T extends Object> {
  const EntityDefinition({
    required this.name,
    this.table,
    required this.columns,
    this.relations = const [],
    required this.fromRow,
    required this.toRow,
  });

  final String name;
  final String? table;
  final List<ColumnDefinition> columns;
  final List<RelationDefinition> relations;
  final T Function(EntityRow row) fromRow;
  final Map<String, Object?> Function(T entity) toRow;

  Map<String, Object?> rowOf(Object entity) => toRow(entity as T);
}

final class ColumnDefinition {
  const ColumnDefinition({required this.field, this.name, this.isId = false});

  final String field;
  final String? name;
  final bool isId;
}

enum RelationKind { manyToOne, oneToMany }

final class RelationDefinition {
  const RelationDefinition({
    required this.kind,
    required this.field,
    required this.key,
    required this.target,
  });

  final RelationKind kind;
  final String field;
  final String key;
  final Type target;
}

final class EntityRow {
  EntityRow(
    EntityDefinition<Object> entity,
    this._values, {
    Map<String, Object?> relations = const {},
  }) : _relations = relations;

  final Map<String, Object?> _values;
  final Map<String, Object?> _relations;

  int integer(String field) => _values[field]! as int;
  int? integerOrNull(String field) => _values[field] as int?;
  String text(String field) => _values[field]! as String;
  T? entityOrNull<T extends Object>(String field) => _relations[field] as T?;
  List<T> entities<T extends Object>(String field) =>
      entitiesOrNull<T>(field) ?? const [];
  List<T>? entitiesOrNull<T extends Object>(String field) =>
      (_relations[field] as List?)?.cast<T>();
}
''',
  };

  static const blog = {
    'lib/entities/user.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';

@Entity(table: 'users')
final class User {
  const User({this.id, required this.name, this.posts = const []});

  @Id()
  final int? id;
  final String name;
  @OneToMany(mappedBy: 'authorId')
  final List<Post> posts;
}
''',
    'lib/entities/post.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'comment.dart';
import 'user.dart';

@Entity(table: 'posts')
final class Post {
  const Post({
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
''',
    'lib/entities/comment.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';
import 'user.dart';

@Entity()
class Comment(
  @Id() final int? id,
  final String body,
  final int postId,
  final int? writerId, {
  @ManyToOne(field: 'writerId') final User? author,
  @ManyToOne() final Post? post,
});
''',
    'lib/entities/owned.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

abstract class Owned<T extends Object> {
  int? ownerId;
  @ManyToOne()
  T? owner;
}
''',
    'lib/entities/http_link.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'owned.dart';
import 'user.dart';
import 'visit.dart';

@Entity()
class HTTPLink extends Owned<User> {
  HTTPLink(this.id);

  @Id()
  final String id;
  @OneToMany()
  late List<Visit> visits;
}
''',
    'lib/entities/visit.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

@Entity()
class Visit {
  Visit(this.id, this.httpLinkId);

  @Id()
  final int id;
  final String httpLinkId;
}
''',
    'lib/entities/category.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

@Entity()
class Category {
  Category(this.id, this.parentId);

  @Id()
  final int id;
  final int? parentId;
  @ManyToOne()
  Category? parent;
  @OneToMany(mappedBy: 'parentId')
  List<Category> children = const [];
}
''',
    'lib/entities/label.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

@Entity()
class Label {
  Label(this.id, this.name);

  @Id()
  final int id;
  final String name;
}
''',
    'lib/repositories/crud_repository.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

abstract class CrudRepository<T extends Object> extends RatelRepository<T, int> {
  CrudRepository(super.driver);

  Future<List<T>> deep() => findAll(include: {'whatever'});
}
''',
    'lib/repositories/post_repository.dart': r'''
import 'package:ratel_orm/ratel_orm.dart';

import '../entities/post.dart';
import 'crud_repository.dart';

class PostRepository extends CrudRepository<Post> {
  PostRepository(super.driver);

  static const everything = {'nope'};

  Future<List<Post>> feed({bool full = false}) => findAll(include: {
        'author.posts',
        if (full) 'comments.author',
        for (final name in ['post']) 'comments.$name',
      });

  Future<List<Post>> related(Set<String> relations) =>
      findAll(include: {...relations, 'comments' '.post.author'});

  Future<List<Post>> all() => findAll(include: everything);
}
''',
    'lib/search/catalog.dart': '''
class Catalog {
  Future<List<String>> findAll({Set<String> include = const {}}) async =>
      [...include];

  Future<List<String>> found() => findAll(include: {'nope'});
}
''',
    'lib/search/post_search.dart': '''
import '../entities/post.dart';
import '../repositories/post_repository.dart';
import 'catalog.dart';

extension PostSearch on PostRepository {
  Future<List<Post>> find(String text, {Set<String> include = const {}}) =>
      findAll();
}

extension type Shelf(PostRepository posts) implements PostRepository {
  Future<List<Post>> findAll({Set<String> include = const {}}) =>
      posts.findAll();

  Future<List<Post>> shelved() => findAll(include: {'nope'});
}

abstract final class Searches {
  static Future<void> run(PostRepository posts, Catalog catalog) async {
    await catalog.findAll(include: {'nope'});
    await PostSearch(posts).find('a', include: {'nope'});
    await Shelf(posts).findAll(include: {'nope'});
    await posts.findById(1, include: {'author', 'comments.author.posts'});
  }
}
''',
    'bin/main.dart': '''
void main() {}
''',
  };

  static const probe = {
    'tool/probe.dart': r'''
import 'dart:convert';
import 'dart:io';

import 'package:blog/entities/comment.dart';
import 'package:blog/entities/http_link.dart';
import 'package:blog/entities/post.dart';
import 'package:blog/entities/user.dart';
import 'package:blog/entities/visit.dart';
import 'package:ratel_orm/runtime.dart';

import '../.dart_tool/ratel/build/ratel_entity_manifest.dart';

void main() {
  RatelOrmRuntime.install(RatelEntityManifest.manifest);
  final definitions = {
    for (final definition in RatelEntityManifest.manifest.entities)
      definition.name: definition,
  };

  T map<T extends Object>(
    Map<String, Object?> row, [
    Map<String, Object?> relations = const {},
  ]) {
    final definition = definitions['$T']!;
    return definition.fromRow(
      EntityRow(definition, row, relations: relations),
    ) as T;
  }

  const row = {
    'id': 1,
    'title': 'Hi',
    'authorId': 7,
    'author_id': 7,
  };
  final user = map<User>({'id': 7, 'name': 'Ada'});
  final comment = map<Comment>({
    'id': 3,
    'body': 'Nice',
    'postId': 1,
    'post_id': 1,
    'writerId': 7,
    'writer_id': 7,
  }, {'author': user});
  final plain = map<Post>(row);
  final loaded = map<Post>(row, {
    'author': user,
    'comments': <Object>[comment],
  });
  const linkRow = {'id': 'a', 'ownerId': 7, 'owner_id': 7};
  final link = map<HTTPLink>(linkRow);
  final visited = map<HTTPLink>(linkRow, {
    'owner': user,
    'visits': <Object>[Visit(1, 'a')],
  });
  stdout.writeln(jsonEncode({
    'plain': [plain.author, plain.comments, user.posts],
    'loaded': [
      loaded.author?.name,
      for (final comment in loaded.comments!) comment.author?.name,
    ],
    'link': [link.ownerId, link.owner, link.visits.length],
    'visited': [visited.owner?.name, visited.visits.single.id],
    'row': definitions['Post']!.rowOf(loaded),
  }));
}
''',
  };

  static const newspaper = {
    ...blog,
    'lib/posts_controller.dart': '''
import 'package:ratel/ratel.dart' hide Post;

import 'entities/post.dart';

@Controller('/posts')
class PostsController {
  @Get('/')
  Future<List<Post>> list() async => const [];

  @Put('/')
  Future<Response> save(@Body() Post post) async =>
      Response.json(data: post);
}
''',
    'bin/server.dart': '''
void main() {}
''',
    'tool/probe.dart': r'''
import 'dart:convert';
import 'dart:io';

import 'package:newspaper/entities/comment.dart';
import 'package:newspaper/entities/post.dart';
import 'package:newspaper/entities/user.dart';
import 'package:ratel/ratel.dart' hide Post;
import 'package:ratel/runtime.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

void main() {
  final codecs = JsonCodecs(RatelAppManifest.manifest.jsonCodecs);

  Object? encode(Object? value) =>
      jsonDecode(Response.json(data: value).toJson(codecs: codecs));

  const plain = Post(id: 1, title: 'Hi', authorId: 7);
  final loaded = Post(
    id: 1,
    title: 'Hi',
    authorId: 7,
    author: const User(id: 7, name: 'Ada', posts: [plain]),
    comments: [Comment(3, 'Nice', 1, 7, author: const User(name: 'Bob'))],
  );
  stdout.writeln(jsonEncode({
    'plain': encode(plain),
    'loaded': encode([loaded]),
    'decoded': encode(codecs.forType(Post)!.decode!(JsonFields(
      const {
        'title': 'New',
        'authorId': 7,
        'author': {'name': 'Ada'},
      },
      FieldReport(),
    ))),
  }));
}
''',
  };

  static const broken = {
    'lib/entities/user.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';

@Entity()
class User {
  User(this.id);

  @Id()
  final int id;
  @OneToMany(mappedBy: 'author')
  List<Post>? posts;
}
''',
    'lib/entities/post.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'user.dart';

@Entity()
class Post {
  Post(this.id, this.authorId);

  @Id()
  final int id;
  final int authorId;
  @ManyToOne()
  User? author;
}
''',
    'lib/models/plain.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import '../entities/user.dart';

class Plain {
  @ManyToOne()
  User? user;
}
''',
    'lib/entities/strangers.dart': '''
import 'package:ratel_orm/ratel_orm.dart';
import 'package:remote/remote.dart';

import '../models/plain.dart';

@Entity()
class Strangers {
  Strangers(this.id);

  @Id()
  final int id;
  @ManyToOne()
  Plain? plain;
  @OneToMany()
  List<DateTime>? dates;
  @ManyToOne()
  Remote? remote;
  @OneToMany()
  int? count;
  @ManyToOne()
  Missing? missing;
}
''',
    'lib/entities/shapes.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';
import 'user.dart';

@Entity()
class Shapes {
  Shapes(this.id, this.eager, this.missing);

  @Id()
  final int id;
  @ManyToOne()
  final User eager;
  @ManyToOne()
  final User? missing;
  @ManyToOne()
  List<Post>? many;
  @OneToMany()
  Post? one;
  @OneToMany()
  Set<Post>? unique;
  @OneToMany()
  List<Post?>? holes;
}
''',
    'lib/entities/strict.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'user.dart';

@Entity()
class Strict {
  Strict(this.id, this.userId, {required User this.user});

  @Id()
  final int id;
  final int userId;
  @ManyToOne()
  final User? user;
}
''',
    'lib/entities/frozen.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'user.dart';

@Entity()
class Frozen {
  Frozen(this.id, this.userId) : user = null;

  @Id()
  final int id;
  final int userId;
  @ManyToOne()
  final User? user;
}
''',
    'lib/entities/keys.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';
import 'user.dart';

@Entity()
class Keys {
  Keys(this.id, this.writerId);

  @Id()
  final int id;
  final String? writerId;
  @ManyToOne()
  User? writer;
  @ManyToOne()
  User? editor;
  @ManyToOne(field: 'writer')
  User? reviewer;
  @OneToMany()
  List<Post>? posts;
  @ManyToOne(field: 'approver')
  User? approver;
}
''',
    'lib/entities/team.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'member.dart';

@Entity()
class Team {
  Team(this.id);

  @Id()
  final int id;
  @OneToMany()
  List<Member>? members;
}
''',
    'lib/entities/member.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'team.dart';

@Entity()
class Member {
  Member(this.id, this.squadId);

  @Id()
  final int id;
  final int squadId;
  @ManyToOne(field: 'squadId')
  Team? team;
}
''',
    'lib/entities/misnamed.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';
import 'user.dart';

@Entity()
class Misnamed {
  Misnamed(this.id, this.writerKey, this.reviewerId);

  @Id()
  final int id;
  @Column(name: 'writer_id')
  final int? writerKey;
  final int? reviewerId;
  @Transient()
  int? ownerId;
  @ManyToOne(field: 'writer_id')
  User? writer;
  @ManyToOne(field: 'reviewer_id')
  User? reviewer;
  @ManyToOne()
  User? owner;
  @ManyToOne()
  User? approver;
  @ManyToOne(field: '')
  User? editor;
  @OneToMany(mappedBy: '')
  List<Post>? posts;
  @ManyToOne(field: 'editor')
  User? publisher;

  int? get approverId => ownerId;
}
''',
    'lib/entities/followed.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';
import 'user.dart';

abstract class Followed {
  @OneToMany()
  List<Post>? posts;
  @OneToMany(mappedBy: 'followedId')
  List<Post>? pinned;
  @ManyToOne()
  User? owner;
}
''',
    'lib/entities/page.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'followed.dart';

@Entity()
class Page extends Followed {
  Page(this.id);

  @Id()
  final int id;
}
''',
    'lib/entities/site.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'followed.dart';

@Entity()
class Site extends Followed {
  Site(this.id);

  @Id()
  final int id;
}
''',
    'lib/entities/conflicted.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'user.dart';

@Entity()
class Conflicted {
  Conflicted(this.id);

  final int id;
  @Id()
  @ManyToOne()
  User? first;
  @Column(name: 'second_id')
  @ManyToOne()
  User? second;
  @OneToMany()
  @Transient()
  List<User>? third;
  @ManyToOne()
  @OneToMany()
  User? fourth;
}
''',
    'lib/entities/secretive.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'user.dart';

@Entity()
class Secretive {
  Secretive(this.id, this.userId);

  @Id()
  final int id;
  final int userId;
  @ManyToOne(field: 'userId')
  User? _user;

  User? get user => _user;
}
''',
    'lib/entities/unmarked.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import 'post.dart';
import 'user.dart';

@Entity()
class Unmarked {
  Unmarked(this.id, this.user, this.posts);

  @Id()
  final int id;
  final User user;
  User? helper;
  final List<Post>? posts;
}
''',
    'lib/repositories/post_repository.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import '../entities/post.dart';

class PostRepository extends RatelRepository<Post, int> {
  PostRepository(super.driver);

  Future<List<Post>> feed() => findAll(include: {'author', 'writer'});

  Future<Post?> first() => super.findById(1, include: const {'authorId'});
}

mixin Latest on RatelRepository<Post, int> {
  Future<List<Post>> latest() => find(const Query(), include: {'latest'});
}

extension Loading on PostRepository {
  Future<List<Post>> loaded() => findAll(include: {'loaded'});
}

extension type Typed(PostRepository posts) implements PostRepository {
  Future<List<Post>> typed() => findAll(include: {'typed'});
}

class LocalRepository extends RatelRepository<Post, int> {
  LocalRepository(super.driver);

  Future<List<Post>> local() {
    Future<List<Post>> load() {
      Future<List<Post>> nested() => findAll(include: {'nested'});
      return nested();
    }

    return load();
  }
}
''',
    'lib/services/post_service.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import '../entities/post.dart';
import '../repositories/post_repository.dart';

class PostService {
  PostService(this.posts, this.base, this.other);

  final PostRepository posts;
  final RatelRepository<Post, int> base;
  final PostRepository? other;

  Future<void> load(bool deep) async {
    await posts.findAll(include: {'author', 'author.posts.title'});
    await base.find(const Query(), include: deep ? {'comments'} : const {});
    await other?.findById(1, include: {if (deep) 'reviews' else 'author'});
    posts..findAll(include: {...{'spread'}});
  }

  Future<List<Post>> generic<R extends PostRepository>(R repository) =>
      repository.findAll(include: {'generic'});
}
''',
  };

  static const remote = {
    'lib/remote.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

@Entity()
class Remote {
  Remote(this.id);

  @Id()
  final int id;
}
''',
  };

  static const withoutRelations = {
    'lib/entities/tag.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

@Entity()
class Tag {
  Tag(this.id, this.parent);

  @Id()
  final int id;
  final Tag? parent;
}
''',
    'bin/main.dart': '''
void main() {}
''',
  };

  static const withoutInclude = {
    'lib/entities/post.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

@Entity()
class Post {
  Post(this.id);

  @Id()
  final int id;
}
''',
    'lib/repositories/post_repository.dart': '''
import 'package:ratel_orm/ratel_orm.dart';

import '../entities/post.dart';

class PostRepository extends RatelRepository<Post, int> {
  PostRepository(super.driver);

  Future<List<String>> findAll({Set<String> include = const {}}) async =>
      [...include];

  Future<List<String>> names() => findAll(include: {'own'});
}
''',
    'bin/main.dart': '''
void main() {}
''',
  };
}
