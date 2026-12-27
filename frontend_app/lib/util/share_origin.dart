import 'package:flutter/widgets.dart';

/// Where the share sheet points to. iPads, and iPhones from iOS 26, refuse to
/// open it without this. Read it before closing the sheet [context] is in.
Rect shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  if (box is RenderBox && box.hasSize && !box.size.isEmpty) {
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    if (screen.overlaps(rect)) return rect.intersect(screen);
  }
  return const Rect.fromLTWH(0, 0, 1, 1);
}
