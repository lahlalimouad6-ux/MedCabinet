/// Page de résultats renvoyée par le backend (`PageResponse`).
class PageResult<T> {
  const PageResult({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  bool get isLast => page >= totalPages - 1;

  factory PageResult.fromJson(Map<String, dynamic> json, T Function(Map<String, dynamic>) itemFromJson) {
    return PageResult(
      content: (json['content'] as List).map((e) => itemFromJson(e as Map<String, dynamic>)).toList(),
      page: json['page'] as int,
      size: json['size'] as int,
      totalElements: json['totalElements'] as int,
      totalPages: json['totalPages'] as int,
    );
  }
}
