import 'dart:collection';

final class CountedList<E> extends UnmodifiableListView<E> {
  CountedList(super.source);

  int reads = 0;

  @override
  E operator [](int index) {
    reads++;
    return super[index];
  }
}
