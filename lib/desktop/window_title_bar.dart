import 'package:flutter/widgets.dart';

/// Stub: Windows custom title bar — rendered as an empty zero-height box
/// on web and Android. The real implementation required window_manager.
class WindowTitleBar extends StatelessWidget {
  const WindowTitleBar({super.key, this.leftChildren = const <Widget>[]});

  final List<Widget> leftChildren;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
