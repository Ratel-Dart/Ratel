import 'package:ratel_cli/src/engine/emit/route_path.dart';
import 'package:test/test.dart';

void main() {
  for (final (prefix, path, joined) in [
    ('', '/users', '/users'),
    ('/', '/users', '/users'),
    ('/', 'users/:id', '/users/:id'),
    ('/', '/', '/'),
    ('/', '', '/'),
    ('/api', '/users', '/api/users'),
    ('/api/', '/users/', '/api/users'),
    ('api', 'users', '/api/users'),
    ('/api', '/', '/api'),
    ('/api', '', '/api'),
  ]) {
    test("joins the prefix '$prefix' and the path '$path'", () {
      expect(RoutePath.join(prefix, path), joined);
    });
  }
}
