import 'package:duanju_app/drama_series.dart';
import 'package:duanju_app/models.dart';
import 'package:flutter_test/flutter_test.dart';

Drama _drama(String id, String title, {String source = 'hongguo'}) =>
    Drama(id: id, source: source, title: title);

void main() {
  test('groups explicit 季 titles separately from bare numbered suffixes', () {
    final groups = groupDramaSeries([
      _drama('a', '以爱为家第三季'),
      _drama('b', '以爱为家 2季'),
      _drama('c', '以爱为家-1'),
      _drama('d', '以爱为家_4'),
      _drama('e', '别的剧'),
    ]);
    expect(groups, hasLength(3));
    final numbered = groups.firstWhere((group) => group.numberedSeasons);
    final plain = groups.firstWhere(
      (group) => group.title == '以爱为家' && !group.numberedSeasons,
    );
    expect(numbered.title, '以爱为家');
    expect(numbered.seasons.map((season) => season.number), [2, 3]);
    expect(plain.seasons.map((season) => season.number), [1, 4]);
    expect(groups.last.drama.title, '别的剧');
    expect(groups.last.seasons, isEmpty);
  });

  test(
    'underscore-numbered same-name entries use the merged list, not seasons',
    () {
      final groups = groupDramaSeries([
        for (var i = 1; i <= 10; i++) _drama('clip$i', '丝袜淫母_$i'),
      ]);
      expect(groups, hasLength(1));
      expect(groups.single.title, '丝袜淫母');
      expect(groups.single.numberedSeasons, isFalse);
      expect(groups.single.seasons, hasLength(10));
      expect(groups.single.seasons.map((season) => season.number), [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
      ]);
    },
  );

  test('keeps plain same-title duplicates separate from numbered seasons', () {
    final groups = groupDramaSeries([
      _drama('a', '家有几位姑娘，上门的他忙着搞事业啦'),
      _drama('b', '家有几位姑娘，上门的他忙着搞事业啦第二季'),
      _drama('c', '家有几位姑娘，上门的他忙着搞事业啦'),
      _drama('d', '家有几位姑娘，上门的他忙着搞事业啦第1季'),
    ]);
    expect(groups, hasLength(2));
    final numbered = groups.firstWhere((group) => group.numberedSeasons);
    final plain = groups.firstWhere((group) => !group.numberedSeasons);
    expect(numbered.seasons.map((season) => season.number), [1, 2]);
    expect(plain.seasons, hasLength(2));
    expect(
      plain.seasons.every(
        (season) => season.drama.title.contains('第二季') == false,
      ),
      isTrue,
    );
  });

  test('merges exactly identical titles into one group', () {
    final groups = groupDramaSeries([
      _drama('a', '丝袜高跟诱惑道具抽插骚穴呻吟'),
      _drama('b', '丝袜高跟诱惑道具抽插骚穴呻吟'),
    ]);
    expect(groups, hasLength(1));
    expect(groups.single.title, '丝袜高跟诱惑道具抽插骚穴呻吟');
    expect(groups.single.seasons, hasLength(2));
    expect(groups.single.numberedSeasons, isFalse);
  });

  test('does not turn year suffixes into seasons', () {
    final groups = groupDramaSeries([
      _drama('a', '家 2011'),
      _drama('b', '家 2018'),
    ]);
    expect(groups, hasLength(2));
    expect(groups.every((group) => group.seasons.isEmpty), isTrue);
  });

  test('does not merge titles from different sources', () {
    final groups = groupDramaSeries([
      _drama('a', '同名剧1', source: 'hongguo'),
      _drama('b', '同名剧2', source: 'hanxiaoquan'),
    ]);
    expect(groups, hasLength(2));
  });

  test('reads Chinese numbers, numbers and bracketed suffixes', () {
    final groups = groupDramaSeries([
      _drama('a', '某某剧（第二季）'),
      _drama('b', '某某剧 3'),
      _drama('c', '某某剧第10季'),
      _drama('d', '某某剧_11'),
      _drama('e', '某某剧12'),
    ]);
    expect(groups, hasLength(2));
    final numbered = groups.firstWhere((group) => group.numberedSeasons);
    final plain = groups.firstWhere((group) => !group.numberedSeasons);
    expect(numbered.seasons.map((season) => season.number), [2, 10]);
    expect(plain.seasons.map((season) => season.number), [3, 11, 12]);
  });
}
