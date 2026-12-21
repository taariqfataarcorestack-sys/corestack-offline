import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/database/business_migration_engine.dart';
import 'core/database/business_preferences.dart';
import 'core/database/business_repository.dart';
import 'core/database/business_startup_gate.dart';
import 'core/database/chat_database_gateway.dart';
import 'core/navigation/app_route_observer.dart';
import 'core/providers/assistant_provider.dart';
import 'core/providers/asr_provider.dart';
import 'core/providers/backup_reminder_provider.dart';
import 'core/providers/instruction_injection_group_provider.dart';
import 'core/providers/instruction_injection_provider.dart';
import 'core/providers/memory_provider.dart';
import 'core/providers/memory_provider_v2.dart';
import 'core/providers/message_favorites_provider.dart';
import 'core/providers/mcp_provider.dart';
import 'core/providers/quick_phrase_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/providers/tag_provider.dart';
import 'core/providers/tts_provider.dart';
import 'core/providers/user_provider.dart';
import 'core/providers/workspace_provider.dart';
import 'core/providers/world_book_provider.dart';
import 'core/services/chat/chat_service.dart';
import 'core/services/mcp/mcp_tool_service.dart';
import 'core/services/memory/memory_repository.dart';
import 'core/services/skills/skills_service.dart';
import 'core/services/workspace/workspace_runtime.dart';
import 'core/database/sqlite3_runtime.dart'
    show flushBrowserSqlite, initializeBrowserSqlite;
import 'features/home/pages/home_page.dart';
import 'features/home/services/ask_user_interaction_service.dart';
import 'features/home/services/tool_approval_service.dart';
import 'features/search/controllers/conversation_search_controller.dart';
import 'l10n/app_localizations.dart';
import 'theme/custom_theme.dart';
import 'theme/palettes.dart';
import 'theme/theme_factory.dart';

Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsBinding.instance.addObserver(_BrowserDatabaseLifecycleObserver());
  var startupStage = 'initialize browser SQLite';
  try {
    await initializeBrowserSqlite();
    startupStage = 'open the Kelivo database';
    final databaseLease = await ChatDatabaseGateway.instance.acquire(null);
    startupStage = 'migrate browser preferences';
    final businessPreferences = await BusinessStartupGate.migrateAndLoad(
      repository: databaseLease.businessRepository,
      legacyPreferences:
          await SharedPreferencesLegacyBusinessPreferences.open(),
    );
    startupStage = 'initialize the chat service';
    final chatService = ChatService(
      existingRepository: databaseLease.chatRepository,
    );
    runApp(
      _WebApp(
        databaseLease: databaseLease,
        businessPreferences: businessPreferences,
        chatService: chatService,
      ),
    );
  } catch (error, stackTrace) {
    runApp(
      _WebStartupFailure(
        stage: startupStage,
        error: error,
        stackTrace: stackTrace,
      ),
    );
  }
}

final class _BrowserDatabaseLifecycleObserver extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused &&
        state != AppLifecycleState.detached) {
      return;
    }
    unawaited(
      flushBrowserSqlite().catchError((Object error, StackTrace stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'Kelivo browser database',
            context: ErrorDescription(
              'while flushing SQLite data to IndexedDB',
            ),
          ),
        );
      }),
    );
  }
}

class _WebApp extends StatelessWidget {
  const _WebApp({
    required this.databaseLease,
    required this.businessPreferences,
    required this.chatService,
  });

  final ChatDatabaseLease databaseLease;
  final BusinessPreferences businessPreferences;
  final ChatService chatService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<BusinessRepository>.value(
          value: databaseLease.businessRepository,
        ),
        Provider<BusinessPreferences>.value(value: businessPreferences),
        ChangeNotifierProvider(
          create: (_) => UserProvider(preferences: businessPreferences),
        ),
        ChangeNotifierProvider.value(value: chatService),
        ChangeNotifierProvider(create: (_) => McpToolService()),
        ChangeNotifierProvider(create: (_) => ToolApprovalService()),
        ChangeNotifierProvider(create: (_) => AskUserInteractionService()),
        ChangeNotifierProvider(
          create: (ctx) => AssistantProvider(
            preferences: businessPreferences,
            chatService: chatService,
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => WorkspaceProvider(
            store: databaseLease.extensionEntityStore,
            assistants: ctx.read<AssistantProvider>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => SkillsService(
            store: databaseLease.extensionEntityStore,
            bundledAssets: rootBundle,
          ),
        ),
        ChangeNotifierProvider(create: (_) => WorkspaceRuntimeProvider()),
        ChangeNotifierProvider(
          create: (ctx) => ConversationSearchController(
            chatService: chatService,
            assistantProvider: ctx.read<AssistantProvider>(),
            businessPreferences: businessPreferences,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              MessageFavoritesProvider(databaseLease.chatRepository.favorites),
        ),
        ChangeNotifierProvider(
          create: (ctx) => SettingsProvider(
            businessPreferences,
            onProviderModelsRetired: ctx
                .read<AssistantProvider>()
                .clearModelSelectionsForProvider,
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) {
            final settings = ctx.read<SettingsProvider>();
            return BackupReminderProvider(
              preferences: businessPreferences,
              onDisabled: () async {
                if (settings.autoBackupEnabled) {
                  await settings.setAutomaticBackup(false);
                }
              },
            );
          },
        ),
        ChangeNotifierProvider(
          create: (ctx) =>
              AsrProvider(settingsProvider: ctx.read<SettingsProvider>()),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              InstructionInjectionProvider(preferences: businessPreferences),
        ),
        ChangeNotifierProvider(
          create: (_) => WorldBookProvider(preferences: businessPreferences),
        ),
        ChangeNotifierProvider(
          create: (_) => MemoryProviderV2(
            repository: MemoryRepository(businessPreferences),
            chatRepository: databaseLease.chatRepository,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => TagProvider(preferences: businessPreferences),
        ),
        ChangeNotifierProvider(
          create: (_) => TtsProvider(preferences: businessPreferences),
        ),
        ChangeNotifierProvider(
          create: (_) => QuickPhraseProvider(preferences: businessPreferences),
        ),
        ChangeNotifierProvider(
          create: (_) => InstructionInjectionGroupProvider(
            preferences: businessPreferences,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => MemoryProvider(preferences: businessPreferences),
        ),
        ChangeNotifierProvider(
          create: (_) => McpProvider(preferences: businessPreferences),
        ),
      ],
      child: const _WebMaterialApp(),
    );
  }
}

class _WebMaterialApp extends StatelessWidget {
  const _WebMaterialApp();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final custom = settings.selectedCustomTheme;
    final palette =
        settings.themePaletteId == ThemePalettes.customPaletteId &&
            custom != null
        ? buildCustomThemePalette(custom)
        : ThemePalettes.byId(settings.themePaletteId);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kelivo',
      locale: settings.appLocaleForMaterialApp,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: buildLightThemeForScheme(
        palette.light,
        pureBackground: settings.usePureBackground,
        layeredSurfaces: settings.useLayeredSurfaces,
      ),
      darkTheme: buildDarkThemeForScheme(
        palette.dark,
        pureBackground: settings.usePureBackground,
        layeredSurfaces: settings.useLayeredSurfaces,
      ),
      themeMode: settings.themeMode,
      navigatorObservers: [routeObserver],
      home: const _WebHome(),
    );
  }
}

class _WebHome extends StatefulWidget {
  const _WebHome();

  @override
  State<_WebHome> createState() => _WebHomeState();
}

class _WebHomeState extends State<_WebHome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final assistants = context.read<AssistantProvider>();
      await assistants.loaded;
      if (!mounted) return;
      assistants.ensureDefaults(context);
      context.read<ChatService>().setDefaultConversationTitle(
        AppLocalizations.of(context)!.chatServiceDefaultConversationTitle,
      );
    });
  }

  @override
  Widget build(BuildContext context) => const HomePage();
}

class _WebStartupFailure extends StatelessWidget {
  const _WebStartupFailure({
    required this.stage,
    required this.error,
    required this.stackTrace,
  });

  final String stage;
  final Object error;
  final StackTrace stackTrace;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SelectableText(
              'Kelivo could not start in the browser while trying to $stage.\n\n'
              '$error\n\n$stackTrace',
            ),
          ),
        ),
      ),
    ),
  );
}
