String _compactSearchText(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');

/// Scores search result titles by how closely their text matches the query.
/// Exact matches rank above prefix matches, then substring matches, then
/// multi-term/all-character matches, with earlier and shorter matches first.
int searchTitleScore(String title, String query) {
  final q = _compactSearchText(query);
  if (q.isEmpty) return 0;
  final t = _compactSearchText(title);
  if (t.isEmpty) return 0;
  if (t == q) return 100000;
  var score = 0;
  final position = t.indexOf(q);
  if (position == 0) {
    score += 60000;
  } else if (position > 0) {
    score += 40000 - position.clamp(0, 200) * 10;
  }
  if (position >= 0) {
    var occurrences = 0;
    var from = 0;
    while (true) {
      final found = t.indexOf(q, from);
      if (found < 0) break;
      occurrences++;
      from = found + q.length;
    }
    score += (occurrences - 1).clamp(0, 5) * 500;
    score += (1000 - t.length).clamp(0, 1000);
  }
  final terms = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((term) => term.isNotEmpty)
      .map(_compactSearchText)
      .where((term) => term.isNotEmpty)
      .toList();
  if (terms.length > 1) {
    var hits = 0;
    for (final term in terms) {
      if (t.contains(term)) hits++;
    }
    score += hits * 5000;
    if (hits == terms.length) score += 10000;
  }
  // Character-subsequence fallback handles abbreviated/slightly mistyped
  // queries without ranking unrelated titles above real substring matches.
  var cursor = 0;
  var matched = 0;
  final queryChars = q.runes.toList();
  for (final rune in queryChars) {
    final at = t.indexOf(String.fromCharCode(rune), cursor);
    if (at < 0) break;
    matched++;
    cursor = at + 1;
  }
  if (matched == queryChars.length) score += 5000;
  var characterHits = 0;
  for (final rune in queryChars.toSet()) {
    if (t.contains(String.fromCharCode(rune))) characterHits++;
  }
  if (queryChars.isNotEmpty) {
    score += (characterHits * 1000) ~/ queryChars.length;
  }
  return score;
}

List<T> rankSearchResults<T>(
  List<T> results,
  String query,
  Iterable<String> Function(T item) titlesOf,
) {
  final indexed = [
    for (var index = 0; index < results.length; index++)
      (index, results[index], _bestTitleScore(titlesOf(results[index]), query)),
  ];
  indexed.sort((a, b) {
    final byScore = b.$3.compareTo(a.$3);
    return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
  });
  return [for (final item in indexed) item.$2];
}

int _bestTitleScore(Iterable<String> titles, String query) {
  var best = 0;
  for (final title in titles) {
    final score = searchTitleScore(title, query);
    if (score > best) best = score;
  }
  return best;
}
