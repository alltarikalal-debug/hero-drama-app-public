import '../../core/zt.dart';
import 'content_type.dart';
import 'series_model.dart';

/// A home-feed shelf. Metadata comes from `HomeSection`; `items` (series) are
/// hydrated by the data service from `HomeSectionItem` + `Series`.
class HomeSectionModel {
  final String id;
  final String slug;
  final String title;
  final String? subtitle;
  final SectionType sectionType;
  final int sortOrder;
  final List<SeriesModel> items;

  const HomeSectionModel({
    required this.id,
    required this.slug,
    required this.title,
    this.subtitle,
    required this.sectionType,
    this.sortOrder = 0,
    this.items = const [],
  });

  /// Catalogue titles can arrive as "中文 / English". Show one language: the
  /// Chinese half in the zh locale, the English half everywhere else.
  static String singleLanguageTitle(String raw) {
    final i = raw.indexOf(' / ');
    if (i < 0) return raw;
    final a = raw.substring(0, i).trim();
    final b = raw.substring(i + 3).trim();
    if (a.isEmpty || b.isEmpty) return raw;
    final cjk = RegExp(r'[\u3400-\u9fff]');
    if (cjk.hasMatch(a) && !cjk.hasMatch(b)) return ZT.code == 'zh' ? a : b;
    return raw;
  }

  factory HomeSectionModel.fromJson(
    Map<String, dynamic> json, {
    List<SeriesModel> items = const [],
  }) {
    return HomeSectionModel(
      id: json['id'] as String,
      slug: (json['slug'] ?? '') as String,
      title: singleLanguageTitle((json['title'] ?? '') as String),
      subtitle: json['subtitle'] as String?,
      sectionType: SectionType.fromString(json['sectionType'] as String?),
      sortOrder: (json['sortOrder'] as int?) ?? 0,
      items: items,
    );
  }

  HomeSectionModel withItems(List<SeriesModel> newItems) => HomeSectionModel(
        id: id,
        slug: slug,
        title: title,
        subtitle: subtitle,
        sectionType: sectionType,
        sortOrder: sortOrder,
        items: newItems,
      );

  bool get isEmpty => items.isEmpty && sectionType != SectionType.genreGrid;
}
