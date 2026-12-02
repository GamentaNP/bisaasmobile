/// Pure-Dart page shape shared by transport and feature domain layers.
///
/// It deliberately depends only on the envelope's pagination model, not on
/// Dio or localization, so a repository contract can name `Page<T>` without
/// pulling the network stack into `domain/`.
library;

import '../../core/network/api_response.dart';

/// One page of results plus the state needed to ask for the next one.
class Page<T> {
  const Page({
    required this.items,
    this.pagination,
    this.nextCursor,
    this.hasMore = false,
  });

  /// The rows of this page, in server order.
  final List<T> items;

  /// The raw pagination block, when the endpoint published one.
  final Pagination? pagination;

  /// The opaque cursor for the next page, or null when the walk is done.
  final String? nextCursor;

  /// Whether the server says another page exists.
  final bool hasMore;

  /// True when the server advertised another page but gave no cursor to fetch
  /// it with. Continuing would re-request the current page forever.
  bool get isStalled => hasMore && (nextCursor == null || nextCursor!.isEmpty);
}
