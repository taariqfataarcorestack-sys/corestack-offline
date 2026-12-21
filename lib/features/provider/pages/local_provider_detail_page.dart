import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/settings_provider.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../widgets/add_provider_sheet.dart';

class LocalProviderDetailPage extends StatelessWidget {
  const LocalProviderDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final models = settings.localProviderModels.values.toList(growable: false);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsPageLocalModels),
        actions: [
          IconButton(
            tooltip: l10n.addProviderSheetTitle,
            onPressed: () async {
              await showAddProviderSheet(context);
            },
            icon: const Icon(Lucide.Plus),
          ),
        ],
      ),
      body: models.isEmpty
          ? Center(child: Text(l10n.localModelsPageTitle))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: models.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final model = models[index];
                final source =
                    model.localPath ??
                    '${model.repositoryId}/${model.filePath}';
                return Card(
                  child: ListTile(
                    leading: const Icon(Lucide.Box),
                    title: Text(model.displayName),
                    subtitle: SelectableText(source),
                  ),
                );
              },
            ),
    );
  }
}
