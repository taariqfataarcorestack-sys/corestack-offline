import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:llamadart/llamadart.dart';

class DownloadedLocalModel {
  const DownloadedLocalModel({
    this.repositoryId,
    this.filePath,
    this.localPath,
    required this.displayName,
  }) : assert(localPath != null || (repositoryId != null && filePath != null));

  final String? repositoryId;
  final String? filePath;
  final String? localPath;
  final String displayName;

  String get id =>
      localPath == null ? '$repositoryId/$filePath' : 'local:$localPath';

  ModelSource get source {
    final path = localPath;
    if (path != null) return ModelSource.path(path);
    if (!kIsWeb) {
      return ModelSource.huggingFace(
        repoId: repositoryId!,
        revision: 'main',
        filePath: filePath!,
      );
    }
    return ModelSource.url(
      Uri(
        scheme: 'https',
        host: 'huggingface.co',
        pathSegments: [
          ...repositoryId!.split('/'),
          'resolve',
          'main',
          ...filePath!.split('/'),
        ],
        queryParameters: const {'download': 'true'},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    if (repositoryId != null) 'repositoryId': repositoryId,
    if (filePath != null) 'filePath': filePath,
    if (localPath != null) 'localPath': localPath,
    'displayName': displayName,
  };

  factory DownloadedLocalModel.fromJson(Map<String, dynamic> json) {
    final repositoryId = json['repositoryId'];
    final filePath = json['filePath'];
    final localPath = json['localPath'];
    final displayName = json['displayName'];
    final hasRepositorySource =
        repositoryId is String &&
        repositoryId.trim().isNotEmpty &&
        filePath is String &&
        filePath.trim().isNotEmpty;
    final hasLocalPath = localPath is String && localPath.trim().isNotEmpty;
    final hasRepositoryFields = repositoryId != null || filePath != null;
    if (hasRepositoryFields != hasRepositorySource ||
        hasRepositorySource == hasLocalPath ||
        displayName is! String ||
        displayName.trim().isEmpty) {
      throw const FormatException('Invalid downloaded local model metadata.');
    }
    return DownloadedLocalModel(
      repositoryId: hasRepositorySource ? repositoryId : null,
      filePath: hasRepositorySource ? filePath : null,
      localPath: hasLocalPath ? localPath : null,
      displayName: displayName,
    );
  }
}
