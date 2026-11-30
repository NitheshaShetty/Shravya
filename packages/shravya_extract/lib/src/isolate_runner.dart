import 'dart:async';
import 'dart:isolate';

import 'package:shravya_contracts/shravya_contracts.dart';

import 'cancel.dart';
import 'extractor.dart';

/// Creates the real extractor inside the worker isolate. Must be a top-level
/// or static function, so it can be sent to the isolate.
typedef ExtractorFactory = Extractor Function();

/// Runs extractions in one long-lived background isolate (plan 4.2).
///
/// - The UI isolate never runs PDFium or layout code.
/// - Jobs run one at a time, in the order they were started, because PDFium
///   is not thread-safe.
/// - Chunks and progress are forwarded to the caller's sink and callback, in
///   order, on the caller's isolate.
class IsolateExtractor implements Extractor {
  IsolateExtractor(this._factory);

  final ExtractorFactory _factory;
  Future<void> _queue = Future.value();
  Isolate? _isolate;
  SendPort? _toWorker;
  final ReceivePort _fromWorker = ReceivePort();
  final Map<int, _Job> _jobs = {};
  int _nextId = 0;
  Completer<void>? _ready;

  @override
  Future<ExtractionResult> extract(
    ExtractionInput input,
    ExtractionSink sink, {
    ExtractionOptions options = const ExtractionOptions(),
    CancelToken? cancel,
    void Function(ExtractionProgress progress)? onProgress,
  }) {
    final job = _Job(_nextId++, input, options, sink, cancel, onProgress);
    final run = _queue.then((_) => _run(job));
    // The next job waits for this one, whether it succeeds or fails.
    _queue = run.then((_) {}, onError: (_) {});
    return run;
  }

  /// Stops the worker isolate. Jobs still queued fail.
  Future<void> close() async {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _fromWorker.close();
  }

  Future<void> _start() async {
    if (_ready != null) return _ready!.future;
    final ready = _ready = Completer<void>();
    _fromWorker.listen(_onMessage);
    _isolate = await Isolate.spawn(
      _workerMain,
      _WorkerStart(_fromWorker.sendPort, _factory),
    );
    return ready.future;
  }

  Future<ExtractionResult> _run(_Job job) async {
    await _start();
    if (job.cancel?.isCancelled ?? false) {
      await job.sink.abort();
      throw const ExtractionException(
        ExtractionErrors.cancelled,
        'Cancelled before it started.',
      );
    }
    _jobs[job.id] = job;
    // Forward a cancel to the worker as soon as the caller asks for it.
    job.cancelWatch = job.cancel == null
        ? null
        : Timer.periodic(const Duration(milliseconds: 50), (t) {
            if (job.cancel!.isCancelled) {
              _toWorker!.send(_Cancel(job.id));
              t.cancel();
            }
          });
    _toWorker!.send(_Start(job.id, job.input, job.options));
    try {
      return await job.done.future;
    } finally {
      job.cancelWatch?.cancel();
      _jobs.remove(job.id);
    }
  }

  void _onMessage(Object? message) {
    if (message is SendPort) {
      _toWorker = message;
      _ready!.complete();
      return;
    }
    final m = message! as _FromWorker;
    final job = _jobs[m.jobId];
    if (job == null) return;
    // Sink calls are async; run them strictly in message order.
    job.forwarding = job.forwarding.then((_) async {
      switch (m) {
        case _Progress(:final progress):
          job.onProgress?.call(progress);
        case _Chunk(:final chunk):
          await job.sink.addChunk(chunk);
        case _Complete(:final result):
          await job.sink.complete(result.manifest);
          job.done.complete(result);
        case _Failed(:final code, :final detail):
          await job.sink.abort();
          job.done.completeError(ExtractionException(code, detail));
      }
    });
  }
}

class _Job {
  _Job(
    this.id,
    this.input,
    this.options,
    this.sink,
    this.cancel,
    this.onProgress,
  );

  final int id;
  final ExtractionInput input;
  final ExtractionOptions options;
  final ExtractionSink sink;
  final CancelToken? cancel;
  final void Function(ExtractionProgress)? onProgress;
  final Completer<ExtractionResult> done = Completer();
  Future<void> forwarding = Future.value();
  Timer? cancelWatch;
}

// Messages. All fields are plain data or models, so they can cross isolates.

class _WorkerStart {
  _WorkerStart(this.toMain, this.factory);
  final SendPort toMain;
  final ExtractorFactory factory;
}

class _Start {
  _Start(this.jobId, this.input, this.options);
  final int jobId;
  final ExtractionInput input;
  final ExtractionOptions options;
}

class _Cancel {
  _Cancel(this.jobId);
  final int jobId;
}

sealed class _FromWorker {
  _FromWorker(this.jobId);
  final int jobId;
}

class _Progress extends _FromWorker {
  _Progress(super.jobId, this.progress);
  final ExtractionProgress progress;
}

class _Chunk extends _FromWorker {
  _Chunk(super.jobId, this.chunk);
  final TextChunk chunk;
}

class _Complete extends _FromWorker {
  _Complete(super.jobId, this.result);
  final ExtractionResult result;
}

class _Failed extends _FromWorker {
  _Failed(super.jobId, this.code, this.detail);
  final String code;
  final String detail;
}

/// Sink inside the worker: forwards to the main isolate. Completion and
/// abort are reported by the worker loop itself, so they are no-ops here.
class _ForwardingSink implements ExtractionSink {
  _ForwardingSink(this.toMain, this.jobId);
  final SendPort toMain;
  final int jobId;

  @override
  Future<void> addChunk(TextChunk chunk) async =>
      toMain.send(_Chunk(jobId, chunk));

  @override
  Future<void> complete(Manifest manifest) async {}

  @override
  Future<void> abort() async {}
}

Future<void> _workerMain(_WorkerStart start) async {
  final inbox = ReceivePort();
  start.toMain.send(inbox.sendPort);
  final extractor = start.factory();
  final tokens = <int, CancelToken>{};
  var running = Future<void>.value();

  await for (final message in inbox) {
    switch (message) {
      case _Cancel(:final jobId):
        tokens[jobId]?.cancel();
      case _Start(:final jobId, :final input, :final options):
        final token = tokens[jobId] = CancelToken();
        running = running.then((_) async {
          try {
            final result = await extractor.extract(
              input,
              _ForwardingSink(start.toMain, jobId),
              options: options,
              cancel: token,
              onProgress: (p) => start.toMain.send(_Progress(jobId, p)),
            );
            start.toMain.send(_Complete(jobId, result));
          } on ExtractionException catch (e) {
            start.toMain.send(_Failed(jobId, e.code, e.detail));
          } catch (e, st) {
            start.toMain.send(
              _Failed(jobId, ExtractionErrors.internal, '$e\n$st'),
            );
          } finally {
            tokens.remove(jobId);
          }
        });
    }
  }
}
