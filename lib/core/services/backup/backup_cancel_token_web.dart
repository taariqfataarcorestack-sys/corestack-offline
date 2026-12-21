import 'dart:async';

final class BackupCancelledException implements Exception {
  const BackupCancelledException({this.isolateExited = true, this.isolateExit});

  final bool isolateExited;
  final Future<void>? isolateExit;

  @override
  String toString() => 'BackupCancelledException';
}

final class BackupCancelToken {
  final Completer<void> _cancelled = Completer<void>();
  var _cancellable = true;
  var _disposed = false;

  int get cellAddress => 0;
  bool get isCancelled => _cancelled.isCompleted;
  bool get cancellable => _cancellable;
  bool get isCellAllocated => !_disposed;
  Future<void> get whenCancelled => _cancelled.future;

  void setCancellable(bool value) => _cancellable = value;

  void retainWorker() {
    if (_disposed) throw StateError('BackupCancelToken disposed');
  }

  void releaseWorker() {}

  void throwIfCancelled() {
    if (isCancelled) throw const BackupCancelledException();
  }

  void cancel() {
    if (!_disposed && _cancellable && !_cancelled.isCompleted) {
      _cancelled.complete();
    }
  }

  void dispose() => _disposed = true;
}

final class IsolateCancelFlag {
  IsolateCancelFlag.fromAddress(int address) : _token = null;
  IsolateCancelFlag.disabled() : _token = null;
  IsolateCancelFlag.forToken(BackupCancelToken token) : _token = token;

  final BackupCancelToken? _token;
  bool get isCancelled => _token?.isCancelled ?? false;

  void throwIfCancelled() {
    if (isCancelled) throw const BackupCancelledException();
  }
}
