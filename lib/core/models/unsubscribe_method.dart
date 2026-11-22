/// Preferred mechanism available to unsubscribe from a sender or mailing list.
enum UnsubscribeMethod {
  /// RFC 8058 one-click POST via `https://` and `List-Unsubscribe-Post`.
  oneClick,

  /// Web unsubscribe link over `https://` without RFC 8058 one-click support.
  https,

  /// Email-based unsubscribe via a `mailto:` URI.
  mailto,

  /// No valid `List-Unsubscribe` mechanism was advertised.
  none,
}
