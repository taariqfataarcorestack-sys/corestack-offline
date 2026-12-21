import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

SvgPicture svgPictureFromPath(
  String path, {
  required double width,
  required double height,
  required SvgTheme theme,
  BoxFit fit = BoxFit.contain,
  ColorFilter? colorFilter,
  Clip clipBehavior = Clip.hardEdge,
  Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
}) {
  final data = Uri.tryParse(path)?.data;
  if (data != null) {
    return SvgPicture.string(
      utf8.decode(data.contentAsBytes()),
      width: width,
      height: height,
      fit: fit,
      theme: theme,
      colorFilter: colorFilter,
      clipBehavior: clipBehavior,
      errorBuilder: errorBuilder,
    );
  }
  return SvgPicture.network(
    path,
    width: width,
    height: height,
    fit: fit,
    theme: theme,
    colorFilter: colorFilter,
    clipBehavior: clipBehavior,
    errorBuilder: errorBuilder,
  );
}
