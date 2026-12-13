part of '../reader_page.dart';

/// Paragraph ideas (段评) loading and the ideas sheet.
extension _ReaderPageIdeas on _ReaderPageState {
  /// Loads the chapter's paragraph ideas. Decoration only: a failure leaves the
  /// reader fully usable with the段评 action hidden.
  Future<void> _loadIdeas(Chapter chapter, int generation) async {
    // `localOnly` means "don't reach the network by yourself", not "ignore the
    // caller". An injected loader is caller-provided data (the same convention
    // as the injected chapter cache), so it is honoured even offline.
    if (widget.localOnly && widget.ideasLoader == null) return;
    final loader = widget.ideasLoader;
    if (loader == null && widget.chapterCache != null) {
      // An injected cache means the caller drives its own data; do not reach
      // for the network behind its back.
      return;
    }
    try {
      final ideas = await (loader ?? _defaultIdeas)(chapter.itemId);
      if (!mounted || generation != _loadGeneration) return;
      if (chapter.itemId != widget.chapters[_index].itemId) return;
      _setState(() {
        _ideas = ideas;
        ++_ideasRevision;
      });
      // Note: Old image-aware caches can still lack paragraph ids. Refresh
      // only when ideas need them; never fabricate ids from display order.
      // .agents/notes/implemented/feature/2026-09-11-reader-paragraph-bubble.md
      if (!_chapterContent.paragraphIdsChecked &&
          ideas.paragraphs.any((paragraph) => paragraph.showsBubble)) {
        unawaited(_refreshCachedChapter(chapter));
      }
    } catch (_) {
      // Keep the section hidden rather than surfacing a failure. Catches Error
      // as well as Exception: ideas are decoration, not a page-level failure.
    }
  }

  /// The in-text paragraph-comment bubble, built during layout so it can be
  /// measured as a placeholder at the end of the paragraph.
  ///
  /// Note: 气泡的门槛与几何规格取自官方客户端 — 见
  /// .agents/notes/implemented/feature/2026-09-11-reader-paragraph-bubble.md
  Widget _buildParagraphBubble(
    int paraIndex,
    int count,
    ParagraphBubbleVariant variant, {
    Chapter? sourceChapter,
    ChapterIdeas? sourceIdeas,
  }) => ReaderParagraphBubble(
    count: count,
    metrics: ReaderBubbleMetrics.forFontSize(
      MediaQuery.textScalerOf(context).scale(_preferences.fontSize),
      variant: variant,
    ),
    preset: _effectivePreset,
    onTap: () => unawaited(
      _showIdeas(
        focusParaIndex: paraIndex,
        sourceChapter: sourceChapter,
        sourceIdeas: sourceIdeas,
      ),
    ),
  );

  Future<void> _showIdeas({
    int? focusParaIndex,
    Chapter? sourceChapter,
    ChapterIdeas? sourceIdeas,
  }) async {
    final ideaSnapshot = sourceIdeas ?? _ideas;
    if (ideaSnapshot.isEmpty) return;
    _setControlsVisible(false);
    final chapter = sourceChapter ?? widget.chapters[_index];
    // Keep immersive on while the sheet is open (#57): the sheet pushes a
    // route, which would otherwise release the system bars. The flag is
    // read by [_syncSystemBars] when the route change lands.
    _ideasSheetOpen = true;
    try {
      await md3ShowModalSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        // 阅读器评论面板：官方玻璃表面（透光 + 模糊 + 边缘高光），不退回
        // solid 实色 —— 实色会把玻璃感整块抹掉，且和「评论面板从底部弹
        // 出」的整体观感冲突。可读性靠两件事保证：
        //   1) 玻璃自带背景模糊，背后的正文被糊掉，不叠字；
        //   2) 面板内的文字颜色跟随**阅读器主题**（米白/青绿/纸张/夜间），
        //      而不是 App 主题色 —— 夜间阅读器背后是黑底，深色字会糊在
        //      黑玻璃上读不出来。
        barrierColor: einkModeNotifier.value
            ? Colors.transparent
            : Colors.black.withValues(alpha: 0.28),
        shape: const RoundedRectangleBorder(borderRadius: Md3Shape.sheetTop),
        clipBehavior: Clip.antiAlias,
        // 官方玻璃材质参数：面板直接压在阅读正文上，所以
        //   1) 模糊要足够大（默认 blur=5 根本压不住背后的正文，会叠字）；
        //   2) 玻璃的色调跟随**阅读器底色**——夜间/墨水屏背后是深底，
        //      用深色玻璃 + 浅色字；米白/青绿/纸张是浅底，用浅色玻璃 +
        //      深色字。这正是「考虑背后的阅读器是白色还是黑色」。
        settings: glass.LiquidGlassSettings(
          blur: 24,
          frost: 8,
          // 直接 alpha 合成，不用 adaptive 的亮度保持：我们要的就是
          // 自己给的深/浅玻璃色，而不是让它去反推背景亮度。
          bodyMode: glass.GlassBodyMode.clear,
          glassColor: _effectivePreset.isDark
              ? const Color(0x40000000)
              : const Color(0x40F5F3EE),
          saturation: 1.2,
        ),
        builder: (context) => Material(
          // Material 祖先：没有它，评论正文里的裸 `Text` 会退回 Flutter 的
          // 兜底样式（黄荧光笔高亮 + 黄下划线）。这里仍是透明材质，只为
          // 提供文字样式与方向，不遮住玻璃。
          type: MaterialType.transparency,
          child: ReaderIdeasSheet(
            ideas: ideaSnapshot,
            preset: _effectivePreset,
            // Each bubble opens only that paragraph's comments.
            initialParaIndex: focusParaIndex,
            loadComments: (paragraph, cursor) async {
              final resolver = widget.commentResolver;
              if (resolver != null) {
                return resolver(chapter.itemId, paragraph, cursor);
              }
              return _defaultComments(
                chapter,
                paragraph,
                ideaSnapshot.itemVersion,
                cursor,
              );
            },
            // 回复按需展开（issue #95）。与段评正文同一套「注入即离线」
            // 约定：调用方自己提供数据时不接网络，也就不给可点的回复入口。
            replyLoader: _ideasReplyLoader(),
          ),
        ),
      );
    } finally {
      // The sheet is gone. Release the immersive hold here only if this
      // route is already current again; otherwise didChangeDependencies
      // releases it once the route regains current status (#57). The
      // sheet route stays present until its close animation ends, so an
      // unconditional release here would sync "not immersive" before
      // that notification lands and flash the status bar for a frame.
      // Guard mounted: if the reader was disposed while the sheet was
      // open, dispose already closed the device session and no stale
      // call may follow it.
      if (mounted && _routeCurrent) {
        _ideasSheetOpen = false;
        _syncSystemBars();
      }
      // 墨水屏：段评面板关闭后刷一次，清掉面板残影。
      _maybeEinkRefresh();
    }
  }

  /// Default idea fetch and comment resolution; see [ReaderPage.ideasLoader].
  Future<ChapterIdeas> _defaultIdeas(String itemId) =>
      ApiClient.instance.chapterIdeas(itemId);

  /// Loads one paragraph's comments.
  ///
  /// Note: the upstream wants `server_channel=38` here, not the 43 the official
  /// presenter assigns, and it needs the chapter version — see
  /// .agents/notes/implemented/feature/2026-09-11-reader-paragraph-bubble.md
  Future<BookCommentPage> _defaultComments(
    Chapter chapter,
    ParagraphIdeas paragraph,
    String ideaVersion,
    String? cursor,
  ) {
    return ApiClient.instance.paragraphComments(
      widget.bookId,
      chapter.itemId,
      itemVersion: chapter.version.isNotEmpty ? chapter.version : ideaVersion,
      paraIndex: paragraph.paraIndex,
      cursor: cursor,
    );
  }

  /// Loads one comment's replies for the paragraph sheet.
  ///
  /// Null when the caller injected its own comment data or when a chapter
  /// cache was injected (both mark an offline caller), which keeps the reply
  /// counter a plain read-only number for them.
  Future<CommentReplyPage> Function(String commentId)? _ideasReplyLoader() {
    if (widget.commentResolver != null ||
        widget.ideasLoader != null ||
        widget.chapterCache != null) {
      return null;
    }
    if (widget.bookId.isEmpty) return null;
    return (commentId) => ApiClient.instance.commentReplies(
      widget.bookId,
      commentId,
      groupId: widget.bookId,
    );
  }
}
