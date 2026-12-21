import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/database/extension_entity_store.dart';
import 'package:Kelivo/core/providers/workspace_provider.dart';

class _MemoryExtensionEntityStore implements ExtensionEntityStore {
  final Map<String, Map<String, dynamic>> entities =
      <String, Map<String, dynamic>>{};

  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  Future<List<ExtensionEntity>> listByKind(String kind) async => [
    for (final entry in entities.entries)
      ExtensionEntity(
        kind: kind,
        id: entry.key,
        payload: entry.value,
        sortOrder: 0,
        updatedAt: DateTime.now().toUtc(),
      ),
  ];

  @override
  Future<ExtensionEntity?> get(String kind, String id) async {
    final payload = entities[id];
    if (payload == null) return null;
    return ExtensionEntity(
      kind: kind,
      id: id,
      payload: payload,
      sortOrder: 0,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<void> upsert(
    String kind,
    String id,
    Map<String, dynamic> payload, {
    int? sortOrder,
    String? ownerId,
  }) async {
    entities[id] = payload;
  }

  @override
  Future<void> delete(String kind, String id) async {
    entities.remove(id);
  }

  @override
  Stream<List<ExtensionEntity>> watchKind(String kind) =>
      const Stream<List<ExtensionEntity>>.empty();
}

void main() {
  test(
    'browser workspaces preserve metadata without accessing native files',
    () async {
      final store = _MemoryExtensionEntityStore();
      final provider = WorkspaceProvider(store: store);
      addTearDown(provider.dispose);
      await provider.loaded;

      final workspace = await provider.create(name: 'Browser workspace');
      expect(provider.byId(workspace.id), isNotNull);
      expect(store.entities[workspace.id], isNotNull);
      await expectLater(
        provider.hostRootFor(workspace),
        throwsA(isA<UnsupportedError>()),
      );

      await provider.update(workspace.copyWith(name: 'Renamed'));
      expect(provider.byId(workspace.id)?.name, 'Renamed');

      await provider.delete(workspace.id);
      expect(provider.byId(workspace.id), isNull);
      expect(store.entities, isEmpty);
    },
    skip: !kIsWeb,
  );
}
