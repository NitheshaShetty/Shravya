import 'extractor.dart';

/// Cancels an extraction (spec 4.6: stop within 1 s).
///
/// Extractors call [checkpoint] between pages and on long pages. It yields to
/// the event loop first, so a cancel message that arrived from another
/// isolate is processed before the check.
class CancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  /// Cancels, and tells every listener straight away.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final l in List.of(_listeners)) {
      l();
    }
  }

  /// Calls [listener] once when [cancel] is called (immediately if it already
  /// was). Returns a function that removes the listener.
  void Function() onCancel(void Function() listener) {
    if (_cancelled) {
      listener();
      return () {};
    }
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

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
