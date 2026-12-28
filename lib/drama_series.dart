import 'models.dart';

/// One visible poster in Discover or search. [seasons] is populated when the
/// poster combines multiple same-source entries that differ only by a trailing
/// season marker (for example `某剧`, `某剧2季`, `某剧-3`).
class DramaSeriesGroup {
  const DramaSeriesGroup({
    required this.drama,
    required this.title,
    required this.key,
    required this.seasons,
    required this.members,
    this.numberedSeasons = false,
  });

  final Drama drama;
  final String title;
  final String key;
  final List<DramaSeason> seasons;
  final List<Drama> members;

  /// Whether these seasons came from explicit season numbers in their titles.
  /// Such groups use the regular 系列多季 picker instead of the flat merged
  /// video list used for exact-title duplicates.
  final bool numberedSeasons;
}

class _ParsedSeriesTitle {
  const _ParsedSeriesTitle(
    this.base,
    this.key,
    this.number, {
    this.explicitSeason = false,
  });
  final String base;
  final String key;
  final int? number;

  /// True only when the title explicitly said 季/部 (for example 第2季, 2季,
  /// 第二部, or （第二季）). Bare _1, -2, (3) or trailing numbers are kept in
  /// the plain same-name merged list instead of becoming a season picker.
  final bool explicitSeason;
}

const _chineseDigits = <String, int>{
  '零': 0,
  '〇': 0,
  '一': 1,
  '二': 2,
  '两': 2,
  '三': 3,
  '四': 4,
  '五': 5,
  '六': 6,
  '七': 7,
  '八': 8,
  '九': 9,
};

int? _chineseNumber(String value) {
  var total = 0;
  var current = 0;
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    final digit = _chineseDigits[char];
    if (digit != null) {
      current = digit;
    } else if (char == '十') {
      if (current == 0) current = 1;
      total += current * 10;
      current = 0;
    } else {
      return null;
    }
  }
  return total + current;
}

int? _parseSeasonNumber(String value) {
  final text = value.trim();
  if (RegExp(r'^[0-9０-９]{1,2}$').hasMatch(text)) {
    var ascii = text;
    const full = '０１２３４５６７８９';
    for (var i = 0; i < full.length; i++) {
      ascii = ascii.replaceAll(full[i], '$i');
    }
    return int.tryParse(ascii);
  }
  if (RegExp(r'^[零〇一二三四五六七八九十两]{1,3}$').hasMatch(text)) {
    return _chineseNumber(text);
  }
  return null;
}

int? _seasonTokenNumber(String token) {
  var value = token.trim();
  value = value.replaceFirst(RegExp(r'^第\s*'), '');
  value = value.replaceFirst(RegExp(r'\s*(?:季|部)\s*$'), '').trim();
  final number = _parseSeasonNumber(value);
  return number != null && number >= 1 && number <= 99 ? number : null;
}

String _baseWithoutPrefix(String value) {
  var base = value.trim();
  while (true) {
    final before = base;
    base = base.replaceFirst(RegExp(r'[\s\u3000\-_—–·.:：]+$'), '');
    if (base.endsWith('第')) {
      base = base.substring(0, base.length - 1).trimRight();
    }
    if (base == before) return base;
  }
}

_ParsedSeriesTitle? _parseSeriesTitle(String title) {
  var text = title.trim();
  if (text.isEmpty) return null;

  // Some sources wrap the marker: 「某剧（第二季）」/「某剧(2)」.
  const closing = {')': '(', '）': '（', ']': '[', '】': '【'};
  final last = text.substring(text.length - 1);
  if (closing[last] case final open?) {
    final start = text.lastIndexOf(open);
    if (start > 0) {
      final inner = text.substring(start + 1, text.length - 1);
      final number = _seasonTokenNumber(inner);
      if (number != null) {
        final base = _baseWithoutPrefix(text.substring(0, start));
        final key = base.replaceAll(RegExp(r'\s+'), '').toLowerCase();
        if (base.isNotEmpty && key.isNotEmpty) {
          return _ParsedSeriesTitle(
            base,
            key,
            number,
            explicitSeason: RegExp(r'[季部]').hasMatch(inner),
          );
        }
      }
    }
  }

  final hadSeasonWord = RegExp(r'\s*(?:季|部)\s*$').hasMatch(text);
  if (hadSeasonWord) text = text.replaceFirst(RegExp(r'\s*(?:季|部)\s*$'), '');
  final match = RegExp(
    r'([0-9０-９]{1,2}|[零〇一二三四五六七八九十两]{1,3})$',
  ).firstMatch(text);
  if (match == null) return null;
  if (match.start > 0) {
    final previous = text[match.start - 1];
    if (RegExp(r'[0-9０-９零〇一二三四五六七八九十两]').hasMatch(previous)) {
      return null;
    }
  }
  final number = _parseSeasonNumber(match.group(1)!);
  if (number == null || number < 1 || number > 99) return null;
  final base = _baseWithoutPrefix(text.substring(0, match.start));
  final key = base.replaceAll(RegExp(r'\s+'), '').toLowerCase();
  if (base.isEmpty || key.isEmpty) return null;
  return _ParsedSeriesTitle(base, key, number, explicitSeason: hadSeasonWord);
}

DramaSeriesGroup _single(Drama drama, _ParsedSeriesTitle? parsed) =>
    DramaSeriesGroup(
      drama: drama,
      title: parsed?.base ?? drama.title.trim(),
      key:
          parsed?.key ??
          drama.title.trim().replaceAll(RegExp(r'\s+'), '').toLowerCase(),
      seasons: const [],
      members: [drama],
      numberedSeasons: parsed?.explicitSeason ?? false,
    );

int? dramaSeriesSeasonNumber(String title) => _parseSeriesTitle(title)?.number;

bool dramaTitleHasSeason(String title) => _parseSeriesTitle(title) != null;

List<DramaSeriesGroup> groupDramaSeries(List<Drama> items) {
  if (items.length < 2) {
    return [
      for (final drama in items) _single(drama, _parseSeriesTitle(drama.title)),
    ];
  }
  final parsed = [
    for (final drama in items)
      _parseSeriesTitle(drama.title) ??
          _ParsedSeriesTitle(
            drama.title.trim(),
            drama.title.trim().replaceAll(RegExp(r'\s+'), '').toLowerCase(),
            null,
          ),
  ];
  // Numbered seasons and plain same-title duplicates are intentionally separate
  // groups: the first gets the season picker, the second the merged-video list.
  String bucketKey(Drama drama, _ParsedSeriesTitle value) =>
      '${drama.source}\u0000${value.explicitSeason ? 'season' : 'plain'}\u0000${value.key}';
  final byKey = <String, List<int>>{};
  for (var i = 0; i < items.length; i++) {
    byKey.putIfAbsent(bucketKey(items[i], parsed[i]), () => []).add(i);
  }

  final consumed = <int>{};
  final result = <DramaSeriesGroup>[];
  for (var i = 0; i < items.length; i++) {
    if (consumed.contains(i)) continue;
    final value = parsed[i];
    final indices = byKey[bucketKey(items[i], value)]!;
    if (indices.length < 2) {
      result.add(_single(items[i], value));
      continue;
    }

    final unnumbered = indices.every((index) => parsed[index].number == null);
    final ordered = [...indices]
      ..sort((a, b) {
        final an = parsed[a].number ?? (unnumbered ? 0 : 1);
        final bn = parsed[b].number ?? (unnumbered ? 0 : 1);
        final byNumber = an.compareTo(bn);
        return byNumber != 0 ? byNumber : a.compareTo(b);
      });
    for (final index in indices) {
      consumed.add(index);
    }
    final seasons = <DramaSeason>[];
    for (var ordinal = 0; ordinal < ordered.length; ordinal++) {
      final index = ordered[ordinal];
      final parsedNumber = parsed[index].number;
      final number = parsedNumber ?? (unnumbered ? ordinal + 1 : 1);
      seasons.add(DramaSeason(number: number, drama: items[index]));
    }
    final lead = seasons.first.drama.copyWith(title: value.base);
    result.add(
      DramaSeriesGroup(
        drama: lead,
        title: value.base,
        key: value.key,
        seasons: List.unmodifiable(seasons),
        members: List.unmodifiable([
          for (final season in seasons) season.drama,
        ]),
        numberedSeasons:
            value.explicitSeason &&
            seasons.map((season) => season.number).toSet().length > 1,
      ),
    );
  }
  return result;
}
