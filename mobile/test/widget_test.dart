import 'package:flutter_test/flutter_test.dart';
import 'package:roomsync/main.dart';

void main() {
  test('Remainder and rupee parsing', () {
    expect(divide(100, ['a', 'b', 'c']), {'a': 34, 'b': 33, 'c': 33});
    expect(cents('100.05'), 10005);
    expect(cents('7.777'), 0);
  });
}
