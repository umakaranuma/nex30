import 'local_store.dart';

/// One pending remote write.
class SyncOp {
  SyncOp({
    required this.table,
    required this.key,
    required this.row,
    this.isDelete = false,
  });

  final String table;

  /// Row identity: the id, or `ownerId|date` for daily logs and
  /// measurements.
  final String key;
  final Map<String, dynamic> row;
  final bool isDelete;

  Map<String, dynamic> toJson() => {
    'table': table,
    'key': key,
    'row': row,
    'delete': isDelete,
  };

  factory SyncOp.fromJson(Map<String, dynamic> j) => SyncOp(
    table: j['table'] as String,
    key: j['key'] as String,
    row: Map<String, dynamic>.from(j['row'] as Map),
    isDelete: j['delete'] as bool? ?? false,
  );
}

/// Persistent, ordered queue of writes waiting for the network.
class Outbox {
  Outbox(this._store) {
    List<SyncOp> load(String key) => [
      for (final o in (_store.read(key)?['ops'] as List? ?? const []))
        SyncOp.fromJson(Map<String, dynamic>.from(o as Map)),
    ];
    _ops.addAll(load(_pendingKey));
    _rejected.addAll(load(_rejectedKey));
  }

  static const _pendingKey = 'outbox';
  static const _rejectedKey = 'rejected';

  final LocalStore _store;
  final _ops = <SyncOp>[];
  final _rejected = <SyncOp>[];
  Future<void>? _flushing;

  List<SyncOp> get pending => List.unmodifiable(_ops);
  List<SyncOp> get rejected => List.unmodifiable(_rejected);

  /// A newer write to the same row replaces the queued one in place, so parent
  /// rows stay ahead of their children.
  Future<void> add(SyncOp op) async {
    final i = _ops.indexWhere((o) => o.table == op.table && o.key == op.key);
    if (i >= 0 && !op.isDelete && !_ops[i].isDelete) {
      _ops[i] = op;
    } else {
      if (i >= 0) _ops.removeAt(i);
      _ops.add(op);
    }
    await _save();
  }

  Future<void> discardWhere(bool Function(SyncOp) test) async {
    _ops.removeWhere(test);
    _rejected.removeWhere(test);
    await _save();
  }

  Future<void> clear() => discardWhere((_) => true);

  /// Pushes queued writes in order. A [isPermanent] failure (the server refused
  /// the row) is set aside; any other failure stops and retries later.
  Future<void> flush(
    Future<void> Function(SyncOp) push,
    bool Function(Object error) isPermanent,
  ) {
    return _flushing ??= _flush(
      push,
      isPermanent,
    ).whenComplete(() => _flushing = null);
  }

  Future<void> _flush(
    Future<void> Function(SyncOp) push,
    bool Function(Object error) isPermanent,
  ) async {
    while (_ops.isNotEmpty) {
      final op = _ops.first;
      try {
        await push(op);
      } catch (e) {
        if (!isPermanent(e)) return;
        _rejected.add(op);
      }
      // Remove this exact instance: it may have been replaced mid-flight.
      _ops.removeWhere((o) => identical(o, op));
      await _save();
    }
  }

  Future<void> _save() async {
    await _store.write(_pendingKey, {
      'ops': [for (final o in _ops) o.toJson()],
    });
    await _store.write(_rejectedKey, {
      'ops': [for (final o in _rejected) o.toJson()],
    });
  }
}

/// Server rows win, except rows with local writes the server has not accepted.
Map<String, T> mergeRows<T>({
  required Map<String, T> local,
  required Map<String, T> remote,
  required Iterable<SyncOp> unsynced,
}) {
  final result = Map<String, T>.of(remote);
  for (final op in unsynced) {
    if (op.isDelete) {
      result.remove(op.key);
    } else if (local[op.key] != null) {
      result[op.key] = local[op.key] as T;
    }
  }
  return result;
}
