// 仅用于验证：返回公开 HLS 测试流（Big Buck Bunny）。
const STREAM = 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8';
const CATEGORIES = [{ id: 'test', name: '测试' }];

function makeDrama(sourceId) {
  const title = '测试视频 Big Buck Bunny';
  return {
    id: host.dramaId(sourceId),
    source: host.source,
    sourceId,
    title,
    name: title,
    desc: '公开测试流，仅用于验证播放。',
    intro: '公开测试流，仅用于验证播放。',
    totalEpisode: 1,
  };
}

module.exports = {
  categories() {
    return CATEGORIES;
  },
  catalogPage(page, category) {
    if (page > 1) return { items: [], hasMore: false };
    return { items: [makeDrama('demo-1')], hasMore: false };
  },
  search(page, query) {
    const keyword = String(query || '').trim();
    return { items: keyword ? [makeDrama('demo-1')] : [], hasMore: false };
  },
  detail(sourceId) {
    return {
      drama: makeDrama(sourceId),
      chapters: [
        {
          id: host.chapterId(sourceId, '1'),
          source: host.source,
          title: '正片',
          currentEpisode: 1,
        },
      ],
    };
  },
  resolveMedia(task) {
    return {
      url: STREAM,
      referer: '',
      playlist: '',
      quality: 0,
      variants: [],
    };
  },
};
