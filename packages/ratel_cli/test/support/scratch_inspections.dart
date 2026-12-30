abstract final class ScratchInspections {
  static const depot = {
    'lib/models/place.dart': '''
import 'package:ratel/ratel.dart';

class Place {
  Place({required this.street, @Size(max: 3) this.zip});

  @NotBlank()
  final String street;
  final String? zip;
}
''',
    'lib/models/item.dart': '''
import 'package:ratel/ratel.dart';

class Item {
  Item(this.count);

  factory Item.fromJson(Map<String, dynamic> json) =>
      Item(json['count'] as int);

  @Min(1)
  final int count;
}
''',
    'lib/models/money.dart': '''
import 'package:ratel/ratel.dart';

class Money {
  Money(this.cents);

  @Min(0)
  final int cents;

  Money get negated => Money(-cents - 1);
}
''',
    'lib/models/parcel.dart': r'''
import 'package:ratel/ratel.dart';

import 'place.dart';

mixin _$Parcel {
  String get label => throw UnsupportedError('Use the implementation');
  Place get place => throw UnsupportedError('Use the implementation');
}

abstract class Parcel with _$Parcel {
  const factory Parcel({
    @NotBlank() required String label,
    required Place place,
  }) = _Parcel;

  factory Parcel.fromJson(Map<String, dynamic> json) => _Parcel(
        label: json['label'] as String,
        place: Place(street: json['street'] as String),
      );
}

class _Parcel implements Parcel {
  const _Parcel({required this.label, required this.place});

  @override
  final String label;
  @override
  final Place place;
}
''',
    'lib/models/tracked.dart': '''
import 'package:ratel/ratel.dart';

abstract interface class Tracked {
  @NotBlank()
  String get code;
}
''',
    'lib/models/plain.dart': '''
class Plain {
  Plain(this.size);

  Plain.fromJson(Map<String, dynamic> json) : size = json['size'] as int;

  final int size;
}
''',
    'lib/models/shipment.dart': '''
import 'item.dart';
import 'money.dart';
import 'parcel.dart';
import 'place.dart';
import 'plain.dart';
import 'tracked.dart';

class Shipment implements Tracked {
  Shipment({
    required this.code,
    required this.origin,
    this.stop,
    this.items = const [],
    this.depots = const {},
    this.prices = const {},
    this.parcel,
    this.plain,
  });

  factory Shipment.fromJson(Map<String, dynamic> json) {
    Place place(Object? json) =>
        Place(street: (json as Map)['street'] as String, zip: json['zip']);
    List<T> all<T>(Object? json, T Function(Object? json) read) =>
        [for (final value in json as List? ?? const []) read(value)];
    final parcel = json['parcel'] as Map<String, dynamic>?;
    final shipment = Shipment(
      code: json['tracking_code'] as String,
      origin: place(json['origin']),
      stop: json['stop'] == null ? null : place(json['stop']),
      items: all(json['items'], (item) => Item.fromJson(item as Map<String, dynamic>)),
      depots: {
        for (final entry in (json['depots'] as Map? ?? const {}).entries)
          '\${entry.key}': all(entry.value, place),
      },
      prices: {
        for (final entry in (json['prices'] as Map? ?? const {}).entries)
          int.parse('\${entry.key}'): Money(entry.value as int),
      },
      parcel: parcel == null ? null : Parcel.fromJson(parcel),
      plain: json['size'] == null ? null : Plain.fromJson(json),
    );
    return shipment..parent = shipment;
  }

  @override
  final String code;
  final Place origin;
  final Place? stop;
  final List<Item> items;
  final Map<String, List<Place>?> depots;
  final Map<int, Money> prices;
  final Parcel? parcel;
  final Plain? plain;
  Shipment? parent;
  late final Place fallback = throw StateError('Nobody asked for it');
}
''',
    'lib/models/envelope.dart': '''
import 'package:ratel/ratel.dart';

import 'plain.dart';
import 'shipment.dart';

class Envelope {
  Envelope(this.shipment, this.note, {this.plain});

  final Shipment shipment;
  @NotBlank()
  final String note;
  final Plain? plain;
}
''',
    'lib/models/paged.dart': '''
import 'dart:collection';

import 'package:ratel/ratel.dart';

class Paged<T> extends ListBase<T> {
  Paged(this._items, this.total);

  final List<T> _items;
  @Min(1)
  final int total;

  @override
  int get length => _items.length;

  @override
  set length(int value) => _items.length = value;

  @override
  T operator [](int index) => _items[index];

  @override
  void operator []=(int index, T value) => _items[index] = value;
}
''',
    'lib/models/item_roll.dart': '''
import 'item.dart';
import 'paged.dart';

class ItemRoll extends Paged<Item> {
  ItemRoll(super.items, super.total);
}
''',
    'lib/models/price_list.dart': '''
import 'dart:collection';

import 'package:ratel/ratel.dart';

import 'money.dart';

class PriceList<T extends Money> extends UnmodifiableMapView<String, T> {
  PriceList(super.prices, this.currency);

  @NotBlank()
  final String currency;
}
''',
    'lib/models/ledger.dart': '''
import 'package:ratel/ratel.dart';

import 'item.dart';
import 'item_roll.dart';
import 'money.dart';
import 'paged.dart';
import 'place.dart';
import 'price_list.dart';

class Ledger {
  Ledger({Place? office, required this.page, required this.roll, required this.prices})
      : _office = office;

  factory Ledger.fromJson(Map<String, dynamic> json) {
    Place? place(String key) => switch (json[key]) {
          final String street => Place(street: street),
          _ => null,
        };
    final total = json['total'] as int;
    final items = [Item(json['count'] as int)];
    final ledger = Ledger(
      office: place('office'),
      page: Paged(items, total),
      roll: ItemRoll([...items.map((item) => Item(item.count))], total),
      prices: PriceList({'a': Money(json['cents'] as int)}, json['currency'] as String),
    );
    if (place('vault') case final vault?) ledger.vault = vault;
    if (json['note'] case final String note) ledger.note = note;
    return ledger;
  }

  final Place? _office;
  final Paged<Item> page;
  final ItemRoll roll;
  final PriceList<Money> prices;
  late Place vault;
  late final Place archive;
  @NotBlank()
  late String note;

  Place get office => _office!;
}
''',
    'lib/depot_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'models/envelope.dart';
import 'models/ledger.dart';
import 'models/plain.dart';
import 'models/shipment.dart';

@Controller('/depot')
class DepotController {
  @Post('/shipments')
  Future<Response> ship(@Body() Shipment shipment) async => Response.json();

  @Post('/envelopes')
  Future<Response> send(@Body() Envelope envelope) async => Response.json();

  @Post('/plain')
  Future<Response> plain(@Body() Plain plain) async => Response.json();

  @Post('/ledgers')
  Future<Response> open(@Body() Ledger ledger) async => Response.json();
}
''',
    'bin/probe.dart': r'''
import 'dart:convert';
import 'dart:io';

import 'package:depot/models/envelope.dart';
import 'package:depot/models/ledger.dart';
import 'package:depot/models/shipment.dart';
import 'package:ratel/ratel.dart';
import 'package:ratel/runtime.dart';

import '../.dart_tool/ratel/build/ratel_app_manifest.dart';

void main() {
  final codecs = JsonCodecs(RatelAppManifest.manifest.jsonCodecs);

  List<String> decode(Type type, Map<String, Object?> json) {
    final report = FieldReport();
    try {
      codecs.forType(type)!.decode!(JsonFields(json, report));
      report.verify();
      return const [];
    } on ValidationException catch (failure) {
      return [for (final error in failure.errors) '$error'];
    }
  }

  const shipment = {
    'tracking_code': 'T1',
    'origin': {'street': 'Rua A'},
    'stop': {'street': 'Rua B', 'zip': '123'},
    'items': [
      {'count': 1},
    ],
    'depots': {
      'north': [
        {'street': 'Rua C'},
      ],
    },
    'prices': {'5': 100},
    'parcel': {'label': 'books', 'street': 'Rua D'},
    'size': 3,
  };
  const broken = {
    'tracking_code': ' ',
    'origin': {'street': '', 'zip': '1234'},
    'stop': {'street': ' '},
    'items': [
      {'count': 1},
      {'count': 0},
    ],
    'depots': {
      'north': [
        {'street': 'Rua C'},
        {'street': ''},
      ],
    },
    'prices': {'5': -1},
    'parcel': {'label': '', 'street': ''},
  };

  const ledger = {'total': 1, 'count': 1, 'cents': 1, 'currency': 'BRL'};

  stdout.writeln(jsonEncode({
    'ledger': decode(Ledger, ledger),
    'lateLedger': decode(
      Ledger,
      {...ledger, 'office': '', 'vault': '', 'note': ' '},
    ),
    'brokenLedger': decode(
      Ledger,
      {'total': 0, 'count': 0, 'cents': -1, 'currency': ''},
    ),
    'shipment': decode(Shipment, shipment),
    'broken': decode(Shipment, broken),
    'envelope': decode(Envelope, {'shipment': shipment, 'note': 'n'}),
    'brokenEnvelope': decode(Envelope, {
      'shipment': {
        ...shipment,
        'origin': {'street': ''},
      },
      'note': '',
    }),
  }));
}
''',
  };

  static const unreachable = {
    'lib/models/cart.dart': '''
import 'package:ratel/ratel.dart';

class Cart {
  Cart(this.lines, this.quiet, this.chain, this.tree);

  factory Cart.fromJson(Map<String, dynamic> json) =>
      Cart(const [], null, null, null);

  final List<_Line> lines;
  final _Quiet? quiet;
  final Chain<int>? chain;
  final Tree<int>? tree;
  final notes = <Note>[];
}

class _Line {
  _Line(this.name);

  @NotBlank()
  final String name;
}

class _Quiet {
  _Quiet(this.name);

  final String name;
}

class Chain<T> {
  Chain(this.name, this.next);

  @NotBlank()
  final String name;
  final Chain<List<T>>? next;
}

class Tree<T> {
  Tree(this.next);

  final Tree<List<T>>? next;
}

class Note {
  Note(this.text);

  @Min(1)
  final String text;
  @NotBlank()
  final String _author = 'a';

  int get size => _author.length;
}
''',
    'lib/cart_controller.dart': '''
import 'package:ratel/ratel.dart';

import 'models/cart.dart';

@Controller('/carts')
class CartController {
  @Post('/')
  Future<Response> save(@Body() Cart cart) async => Response.json();
}
''',
  };
}
