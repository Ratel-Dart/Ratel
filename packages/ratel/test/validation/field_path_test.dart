import 'package:ratel/src/validation/field_path.dart';
import 'package:test/test.dart';

void main() {
  const root = FieldPath.root();
  final items = FieldPath.field(root, 'items');

  test('joins fields, indexes and map keys', () {
    expect('$root', '');
    expect('$items', 'items');
    final second = FieldPath.item(items, 2);
    expect('$second', 'items[2]');
    expect('${FieldPath.field(second, 'name')}', 'items[2].name');
    expect('${FieldPath.item(second, 0)}', 'items[2][0]');
    final price = FieldPath.entry(FieldPath.field(root, 'prices'), 'en."US"');
    expect('$price', r'prices["en.\"US\""]');
    expect(
        '${FieldPath.field(price, 'amount')}', r'prices["en.\"US\""].amount');
    expect('${FieldPath.field(FieldPath.item(root, 1), 'a')}', '[1].a');
  });

  test('accepts a relative path as the name of a field', () {
    expect('${FieldPath.field(items, '[2].name')}', 'items[2].name');
    expect('${FieldPath.field(items, 'size.width')}', 'items.size.width');
    expect('${FieldPath.field(items, '')}', 'items');
  });

  test('knows how deep it is', () {
    expect(root.depth, 0);
    expect(FieldPath.item(items, 0).depth, 2);
  });

  test('keeps the innermost part of a path that grows too long', () {
    const limit = FieldPath.maxLength;
    final keyed =
        '${FieldPath.field(FieldPath.entry(root, 'k' * 5000), 'street')}';
    expect(keyed, startsWith('…'));
    expect(keyed, endsWith('k"].street'));
    expect(keyed, hasLength(limit + 1));

    FieldPath parent = root;
    for (var depth = 0; depth < limit; depth++) {
      parent = FieldPath.field(parent, 'parent');
    }
    final nested = '${FieldPath.field(parent, 'street')}';
    expect(nested, startsWith('…'));
    expect(nested, endsWith('.parent.street'));
    expect(nested, hasLength(limit + 1));
  });
}
