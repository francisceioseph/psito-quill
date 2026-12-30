// As alterações da Revisão com o lugar delas na página. As contas moram no
// pacote do livro, porque o telefone faz as mesmas (D-161).
import 'dart:ui';

import 'package:psito_quill_book/review.dart' as book;
import 'package:psito_quill_book/review.dart' show ReviewItemOf, ReviewText;

import '../kit/quill_kit.dart';

export 'package:psito_quill_book/review.dart' hide reviewItems;

typedef ReviewItem = ReviewItemOf<TrackedChange>;

extension ReviewItemPlace on ReviewItem {
  bool contains(Offset twips) =>
      changes.any((c) => c.range.any((r) => r.contains(twips)));
}

/// A linha em que [range] começa: o motor não a manda primeiro.
Rect? startOf(List<Rect> range) => range.isEmpty
    ? null
    : range.reduce(
        (a, b) => (a.top - b.top).abs() > 20
            ? (a.top < b.top ? a : b)
            : (a.left <= b.left ? a : b),
      );

Rect? _endOf(List<Rect> range) => range.isEmpty
    ? null
    : range.reduce(
        (a, b) => (a.top - b.top).abs() > 20
            ? (a.top > b.top ? a : b)
            : (a.right >= b.right ? a : b),
      );

bool _meets(TrackedChange a, TrackedChange b) {
  final end = _endOf(a.range), start = startOf(b.range);
  return end != null &&
      start != null &&
      (end.top - start.top).abs() <= 20 &&
      (end.right - start.left).abs() <= 30;
}

List<ReviewItem> reviewItems(
  List<TrackedChange> changes,
  List<ReviewText> texts,
) => book.reviewItems(changes, texts, meets: _meets);
