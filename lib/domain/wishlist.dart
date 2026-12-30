import 'dart:math' as math;

import 'types.dart';

class WishProgress {
  const WishProgress({
    required this.item,
    required this.allocated,
    required this.fraction,
    required this.remaining,
  });

  final WishItem item;
  final double allocated;
  final double fraction; // 0..1
  final double remaining;

  bool get affordable => fraction >= 1;
}

/// Savings jar: the cheapest item is filled first, then the next one.
List<WishProgress> allocateSavings(double saved, List<WishItem> items) {
  var left = math.max(0.0, saved);
  final sorted = [...items]..sort((a, b) => a.price.compareTo(b.price));
  return sorted.map((item) {
    final allocated = math.min(left, item.price);
    left -= allocated;
    return WishProgress(
      item: item,
      allocated: allocated,
      fraction: item.price > 0 ? allocated / item.price : 1,
      remaining: math.max(0.0, item.price - allocated),
    );
  }).toList();
}
