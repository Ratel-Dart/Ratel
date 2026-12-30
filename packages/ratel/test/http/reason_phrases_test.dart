import 'package:ratel/src/http/reason_phrases.dart';
import 'package:test/test.dart';

void main() {
  test('names the common statuses', () {
    expect(ReasonPhrases.of(400), 'Bad Request');
    expect(ReasonPhrases.of(413), 'Payload Too Large');
    expect(ReasonPhrases.of(500), 'Internal Server Error');
  });

  test('falls back to the code for a status it does not know', () {
    expect(ReasonPhrases.of(499), 'Status 499');
  });
}
