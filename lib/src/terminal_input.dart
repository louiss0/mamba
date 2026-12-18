import 'dart:async';
import 'dart:collection';

/// Splits piped input into line-sized answer bundles and gives one bundle to
/// each prompt subscription. Trelis owns a fresh reader for sequential prompt
/// active periods, so a plain single-subscription stream cannot be listened to
/// again. Supplying at most one bundle per subscription also prevents the first
/// reader from buffering every piped answer when the operating system delivers
/// the pipe in one read.
///
/// Input continues flowing while it is small enough to buffer, even when no
/// prompt currently waits for it. That deliberate choice lets end-of-input
/// reach the underlying single-subscription source so a finished command-line
/// process can exit. Once the retained input reaches a bounded high-water
/// mark, the source is paused until another prompt listener drains it.
///
/// Bare carriage returns remain inside the current bundle. This lets a
/// multi-stage scripted prompt receive several Trelis submissions in one line,
/// as in `/select\r\r`; LF and CRLF are the ordinary boundaries between
/// sequential prompt answers.
final class SequentialInputStream extends Stream<String> {
  /// Creates a sequential view over the source stream.
  new(this._source);

  static const _pauseBufferLimit = 64 * 1024;

  final Stream<String> _source;

  final _bundles = Queue<String>();
  var _bufferedLength = 0;
  final _waitingListeners = Queue<StreamController<String>>();
  var _pending = '';
  var _sourceStarted = false;
  var _sourceDone = false;
  var _sourcePaused = false;
  Object? _sourceError;
  StackTrace? _sourceStackTrace;
  StreamSubscription<String>? _sourceSubscription;

  @override
  StreamSubscription<String> listen(
    void Function(String event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final controller = StreamController<String>();
    controller.onCancel = () {
      _waitingListeners.remove(controller);
      _drain();
    };
    _waitingListeners.add(controller);
    _startSource();
    _drain();
    return controller.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  void _startSource() {
    if (_sourceStarted) return;
    _sourceStarted = true;
    _sourceSubscription = _source.listen(
      _appendSource,
      onError: (Object error, StackTrace stackTrace) {
        _sourceError = error;
        _sourceStackTrace = stackTrace;
        _drain();
      },
      onDone: () {
        _sourceDone = true;
        if (_pending.isNotEmpty) {
          _bundles.add(_pending);
          _pending = '';
        }
        _drain();
      },
    );
  }

  void _appendSource(String text) {
    _pending += text;
    _bufferedLength += text.length;
    var newline = _pending.indexOf('\n');
    while (newline >= 0) {
      _bundles.add(_pending.substring(0, newline + 1));
      _pending = _pending.substring(newline + 1);
      newline = _pending.indexOf('\n');
    }
    _drain();
  }

  void _drain() {
    while (_waitingListeners.isNotEmpty && _bundles.isNotEmpty) {
      final listener = _waitingListeners.removeFirst();
      if (listener.isClosed) continue;
      final bundle = _bundles.removeFirst();
      _bufferedLength -= bundle.length;
      listener.add(bundle);
      unawaited(listener.close());
    }
    final error = _sourceError;
    if (error != null) {
      while (_waitingListeners.isNotEmpty) {
        final listener = _waitingListeners.removeFirst();
        if (!listener.isClosed) {
          listener.addError(error, _sourceStackTrace);
          unawaited(listener.close());
        }
      }
    } else if (_sourceDone && _bundles.isEmpty) {
      while (_waitingListeners.isNotEmpty) {
        final listener = _waitingListeners.removeFirst();
        if (!listener.isClosed) unawaited(listener.close());
      }
    }
    _updateSourcePause();
  }

  void _updateSourcePause() {
    final subscription = _sourceSubscription;
    if (subscription == null || _sourceDone) return;
    final shouldPause =
        _waitingListeners.isEmpty && _bufferedLength >= _pauseBufferLimit;
    if (shouldPause == _sourcePaused) return;
    if (shouldPause) {
      subscription.pause();
    } else {
      subscription.resume();
    }
    _sourcePaused = shouldPause;
  }

  /// Stops reading the source. This is intended for tests and process shutdown;
  /// normal prompts leave process stdin ownership with the application.
  Future<void> close() => _sourceSubscription?.cancel() ?? Future<void>.value();
}
