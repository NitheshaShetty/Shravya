import 'extractor.dart';

/// Cancels an extraction (spec 4.6: stop within 1 s).
///
/// Extractors call [checkpoint] between pages and on long pages. It yields to
/// the event loop first, so a cancel message that arrived from another
/// isolate is processed before the check.
class CancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;

  /// Throws `extract.cancelled` if [cancel] has been called.
  void throwIfCancelled() {
    if (_cancelled) {
      throw const ExtractionException(
        ExtractionErrors.cancelled,
        'The extraction was cancelled.',
      );
    }
  }

  /// Lets pending messages run, then [throwIfCancelled].
  Future<void> checkpoint() async {
    await Future<void>.delayed(Duration.zero);
    throwIfCancelled();
  }
}
