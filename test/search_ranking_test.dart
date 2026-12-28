import 'package:duanju_app/search_ranking.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ranks the closest title matches first', () {
    final titles = ['完全无关的节目', '日本丝袜合集', '丝袜', '丝袜高跟诱惑道具抽插骚穴呻吟', '丝袜淫母'];
    final ranked = rankSearchResults<String>(titles, '丝袜', (title) => [title]);
    expect(ranked.first, '丝袜');
    expect(ranked.indexOf('丝袜淫母'), lessThan(ranked.indexOf('丝袜高跟诱惑道具抽插骚穴呻吟')));
    expect(
      ranked.indexOf('丝袜高跟诱惑道具抽插骚穴呻吟'),
      lessThan(ranked.indexOf('日本丝袜合集')),
    );
    expect(ranked.indexOf('日本丝袜合集'), lessThan(ranked.indexOf('完全无关的节目')));
  });
}
