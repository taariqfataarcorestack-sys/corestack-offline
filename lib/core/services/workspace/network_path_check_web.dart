Future<String?> networkTargetForApproval(String path, String cwd) async =>
    isNetworkPathSyntax(path) ? path : null;

bool isNetworkPathSyntax(String path) =>
    path.startsWith(r'\\') ||
    path.startsWith('//') ||
    path == '/net' ||
    path.startsWith('/net/');
