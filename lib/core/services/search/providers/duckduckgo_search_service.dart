import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:html/parser.dart' as parser;

import '../../../../l10n/app_localizations.dart';
import '../search_service.dart';

class DuckDuckGoSearchService extends SearchService<DuckDuckGoOptions> {
  DuckDuckGoSearchService({super.client, bool? isWeb})
    : isWeb = isWeb ?? kIsWeb;

  final bool isWeb;

  @override
  String get name => 'DuckDuckGo';

  @override
  Widget description(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Text(
      l10n.searchProviderDuckDuckGoDescription,
      style: const TextStyle(fontSize: 12),
    );
  }

  @override
  Future<SearchResult> search({
    required String query,
    required SearchCommonOptions commonOptions,
    required DuckDuckGoOptions serviceOptions,
  }) async {
    final region = serviceOptions.region.trim().isNotEmpty
        ? serviceOptions.region.trim()
        : 'us-en';

    try {
      final uri = isWeb
          ? Uri.https('r.jina.ai', '/http://html.duckduckgo.com/html/', {
              'q': query,
              'kl': region,
            })
          : Uri.https('duckduckgo.com', '/html/', {'q': query, 'kl': region});
      final response = await withHttpClient(
        (client) => client
            .get(
              uri,
              headers: isWeb
                  ? const {'Accept': 'text/plain,text/html;q=0.9,*/*;q=0.8'}
                  : const {
                      'User-Agent':
                          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/124.0.0.0 Safari/537.36',
                    },
            )
            .timeout(Duration(milliseconds: commonOptions.timeout)),
      );
      if (response.statusCode != 200) {
        throw Exception('API request failed: ${response.statusCode}');
      }

      if (isWeb) {
        final items = _parseJinaMarkdown(
          response.body,
          commonOptions.resultSize,
        );
        if (items.isNotEmpty) return SearchResult(items: items);
      }

      final document = parser.parse(response.body);
      final items = <SearchResultItem>[];
      for (final result
          in document
              .querySelectorAll('.result')
              .take(commonOptions.resultSize)) {
        final titleElement = result.querySelector('.result__a');
        final urlElement = result.querySelector('.result__url');
        final snippetElement = result.querySelector('.result__snippet');
        final title = titleElement?.text.trim() ?? '';
        final rawUrl =
            titleElement?.attributes['href']?.trim() ??
            urlElement?.text.trim() ??
            '';
        final url = _resolveResultUrl(rawUrl);
        final snippet = snippetElement?.text.trim() ?? '';
        if (title.isEmpty && url.isEmpty && snippet.isEmpty) continue;
        items.add(SearchResultItem(title: title, url: url, text: snippet));
      }

      return SearchResult(items: items);
    } catch (e) {
      throw Exception('DuckDuckGo search failed: $e');
    }
  }

  static String _resolveResultUrl(String raw) {
    if (raw.isEmpty) return raw;
    final normalized = raw.startsWith('//') ? 'https:$raw' : raw;
    final uri = Uri.tryParse(normalized);
    return uri?.queryParameters['uddg'] ?? normalized;
  }

  static List<SearchResultItem> _parseJinaMarkdown(
    String markdown,
    int resultSize,
  ) {
    if (resultSize <= 0) return const [];

    final lines = markdown.split(RegExp(r'\r?\n'));
    final linkPattern = RegExp(r'\[([^\]]+)\]\((https?:\/\/[^)\s]+)\)');
    final items = <SearchResultItem>[];
    final seenUrls = <String>{};

    for (var i = 0; i < lines.length; i++) {
      for (final match in linkPattern.allMatches(lines[i])) {
        final title = match
            .group(1)!
            .replaceAll(RegExp(r'<[^>]+>'), '')
            .replaceAll(RegExp(r'[*_`]'), '')
            .trim();
        final rawUrl = match.group(2)!;
        final url = _resolveResultUrl(rawUrl);
        final uri = Uri.tryParse(url);
        if (title.isEmpty || uri == null || uri.host.isEmpty) continue;
        if (uri.host == 'duckduckgo.com' ||
            uri.host.endsWith('.duckduckgo.com')) {
          continue;
        }
        if (!seenUrls.add(url)) continue;

        var snippet = '';
        for (var j = i + 1; j < lines.length && j <= i + 3; j++) {
          final candidate = lines[j]
              .replaceAll(RegExp(r'^#{1,6}\s*'), '')
              .replaceAll(RegExp(r'[*_`]'), '')
              .replaceAll(RegExp(r'\[([^\]]*)\]\([^)]*\)'), r'$1')
              .trim();
          if (candidate.isEmpty || linkPattern.hasMatch(candidate)) continue;
          snippet = candidate;
          break;
        }
        items.add(SearchResultItem(title: title, url: url, text: snippet));
        if (items.length >= resultSize) return items;
      }
    }

    return items;
  }
}
