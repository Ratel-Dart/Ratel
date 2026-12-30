abstract final class JsonMismatch {
  static bool isCausedBy(Object error) =>
      error is TypeError || error is FormatException || error is ArgumentError;
}
