import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fqapp/services/chapter_text_formatter.dart';
import 'package:fqapp/services/reader_preferences.dart';
import 'package:fqapp/widgets/reader/reader_chapter_layout.dart';

/// 手环同步把 `offsetInChapter` 换算成手机 `textOffset` 时，靠
/// `标题长度 + 1` 做坐标系平移（手环章节文件不含标题行）。
///
/// 这里锁住那个假设：source 坐标里正文首块确实从 `title.length + 1`
/// 开始，且该坐标能落到正文首段的段首。公式一旦失效，手机续读就会
/// 整体偏一个标题的长度。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ReaderChapterLayout layoutFor({required String title, required ChapterContent content}) =>
      ReaderChapterLayout(
        title: title,
        content: content,
        spec: ReaderLayoutSpec(
          viewport: const Size(350, 640),
          textScaler: TextScaler.linear(1),
          preferences: const ReaderPreferences(),
          fontFamily: null,
        ),
      );

  test('正文首块从 title.length + 1 开始', () {
    const title = '第十二章 归途';
    final layout = layoutFor(
      title: title,
      content: ChapterContent(
        blocks: [
          ChapterParagraph('第一段话，用来验证起点。'),
          ChapterParagraph('第二段话。'),
        ],
      ),
    );

    final lead = title.length + 1;
    // display 块 0 是标题，块 1 是正文首段。
    expect(layout.blocks, hasLength(3));
    expect(layout.blocks[1].start, lead);
    // 无文本替换时 source 与 display 同构，映射应保持恒等。
    expect(layout.displayOffsetForSource(lead), lead);
  });

  test('该坐标落在正文首段段首，而不是标题里', () {
    const title = '第十二章 归途';
    final layout = layoutFor(
      title: title,
      content: ChapterContent(
        blocks: [
          for (var i = 0; i < 12; i++)
            ChapterParagraph('第$i段：清晨的风从窗边吹来，带着山间草木的清香。林舟推开木窗。'),
        ],
      ),
    );

    final lead = title.length + 1;
    expect(layout.maxScroll, greaterThan(0), reason: '内容要够长才有滚动空间');
    final scroll = layout.scrollForTextOffset(lead);
    expect(
      scroll,
      moreOrLessEquals(layout.spec.verticalPadding + layout.blocks[1].top),
      reason: 'lead 应把读者送到正文首段段首，而不是标题上',
    );
    expect(layout.textOffsetAtScroll(scroll), lead, reason: '偏移与滚动位置互为逆运算');
  });

  test('标题为空时不额外平移', () {
    final layout = layoutFor(
      title: '',
      content: ChapterContent(
        blocks: [ChapterParagraph('正文从第一个字开始。')],
      ),
    );
    expect(layout.blocks.first.start, 0);
    expect(layout.displayOffsetForSource(0), 0);
  });
}
