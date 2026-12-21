import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/downloaded_local_model.dart';
import 'package:Kelivo/core/providers/settings_provider.dart';
import 'package:Kelivo/core/services/model_spec/model_spec_resolver.dart';

import 'support/business_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'local downloads stay in the library until explicitly connected as a provider',
    () async {
      final harness = await createBusinessTestHarness();
      final settings = SettingsProvider(harness.preferences);
      addTearDown(settings.dispose);
      await settings.loaded;

      const model = DownloadedLocalModel(
        repositoryId: 'owner/repo',
        filePath: 'assistant.gguf',
        displayName: 'Assistant',
      );
      await settings.registerDownloadedLocalModel(model);

      expect(settings.downloadedLocalModels[model.id], isNotNull);
      expect(settings.localProviderModels, isEmpty);
      expect(
        settings
            .getProviderConfig(SettingsProvider.localModelsProviderKey)
            .enabledModels,
        isEmpty,
      );

      await settings.registerLocalProviderModel(model);
      final config = settings.getProviderConfig(
        SettingsProvider.localModelsProviderKey,
      );
      expect(config.enabledModels, [model.id]);
      expect(
        ModelSpecResolver.instance.spec(config, model.id).supportsTool,
        isTrue,
      );
      expect(config.modelOverrides[model.id]['localModel'], model.toJson());

      final restored = SettingsProvider(harness.preferences);
      addTearDown(restored.dispose);
      await restored.loaded;
      expect(
        restored.downloadedLocalModels[model.id]?.displayName,
        'Assistant',
      );
      expect(restored.localProviderModels[model.id]?.displayName, 'Assistant');
    },
  );
}
