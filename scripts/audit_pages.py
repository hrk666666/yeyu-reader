#!/usr/bin/env python3
"""逐页盘点：全站骨架是否已统一到官方玻璃组件。

交接包《迁移卡总览》§五 的门禁之一是「残留 grep」。这个脚本把
「残留 grep」变成**可复现的客观盘点**：逐张卡检查

1. 是否走官方骨架（ApplePage / ArchiveFeaturePage / AdaptiveScaffold /
   GlassScaffold / SettingsScaffold / SettingsArchivePage）；
2. 是否有玻璃分支（页面自己判断 isGlassUi，或经 ArchiveFeaturePage 这类
   内部自带 isGlassUi 分支的壳）；
3. 顶栏是否官方（GlassAppBar.pinned / 官方壳）；
4. 栏按钮是否数据化（barActions / barLeading / GlassBarItem.icon）。

用法：
    python3 scripts/audit_pages.py            # 打印盘点表
    python3 scripts/audit_pages.py --strict   # 非「全屏沉浸页」未统一则退出码 1

「全屏沉浸页」指阅读器 / 漫画 / 播放器：iOS 上它们本来就没有顶部导航栏，
对应物是悬浮工具栏与弹层，不适用 GlassAppBar.pinned。
"""
from __future__ import annotations

import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (卡号, 页面, 文件, 是否全屏沉浸页)
CARDS = [
    ("A1", "首页", "lib/pages/home_page.dart", False),
    ("A2", "短剧", "lib/pages/drama_page.dart", False),
    ("A3", "书架", "lib/pages/library_page.dart", False),
    ("A4", "手环传书", "lib/pages/band_book_page.dart", False),
    ("A5", "我的", "lib/pages/mine_page.dart", False),
    ("B1", "阅读器主壳", "lib/pages/reader_page.dart", True),
    ("B2", "阅读正文/段评", "lib/pages/reader/reader_page_content.dart", True),
    ("B3", "目录面板", "lib/widgets/reader/reader_directory_sheet.dart", True),
    ("B4", "阅读菜单/外观", "lib/widgets/reader/reader_appearance_sheet.dart", True),
    ("B5", "选中划词", "lib/widgets/reader/reader_text_selection.dart", True),
    ("B6", "漫画阅读", "lib/pages/comic/comic_reader_build.dart", True),
    ("C1", "听书主壳", "lib/pages/audio_page.dart", False),
    ("C2", "朗读模式", "lib/pages/listen_mode_page.dart", False),
    ("C3", "短剧播放器", "lib/pages/player_page.dart", True),
    ("C4", "系统TTS设置", "lib/pages/system_tts_settings_page.dart", False),
    ("C5", "阅读统计", "lib/pages/reading_statistics_page.dart", False),
    ("D1", "分类", "lib/pages/category_page.dart", False),
    ("D2", "排行榜", "lib/pages/rank_page.dart", False),
    ("D3", "搜索", "lib/pages/search_page.dart", False),
    ("D4", "书籍详情", "lib/pages/detail_page.dart", False),
    ("D5", "作者页", "lib/pages/author_page.dart", False),
    ("E1", "短剧系列详情", "lib/pages/series_detail_page.dart", False),
    ("E2", "书旗详情", "lib/pages/shuqi_detail_page.dart", False),
    ("E3", "缓存书籍", "lib/pages/cached_books_page.dart", False),
    ("E4", "缓存短剧", "lib/pages/cached_dramas_page.dart", False),
    ("F1", "设置", "lib/pages/settings_page.dart", False),
    ("F2", "设置分类", "lib/pages/settings_category_page.dart", False),
    ("F3", "正文替换", "lib/pages/text_replacement_page.dart", False),
    ("F4", "API服务", "lib/pages/api_service_page.dart", False),
    ("F5", "KOSync", "lib/pages/kosync_settings_page.dart", False),
    ("F6", "备份导入", "lib/pages/library_backup_page.dart", False),
    ("G1", "手环传书进度", "lib/pages/band_book_page.dart", False),
    ("G2", "手环安装包工具", "lib/pages/band_rpk_tool_page.dart", False),
    ("G3", "内置书安装包", "lib/pages/band_seed_page.dart", False),
    ("H1", "关于", "lib/pages/about_page.dart", False),
    ("H2", "日志查看", "lib/pages/log_viewer_page.dart", False),
    ("H3", "番茄历史导入", "lib/pages/fanqie_history_import_page.dart", False),
    ("H4", "手环传输进度", "lib/pages/band_transfer_page.dart", False),
]

OFFICIAL_SHELL = (
    "ApplePage(",
    "ArchiveFeaturePage(",
    "AdaptiveScaffold(",
    "GlassScaffold(",
    "SettingsScaffold(",
    "SettingsArchivePage(",
)

# 自研顶栏：出现即视为残留（交接包要求的「残留 grep」门禁）
FORBIDDEN = ("GlassPinnedBar", "GlassPinnedBarChrome", "AppleGlassBar")


def read(rel: str) -> str | None:
    path = os.path.join(ROOT, rel)
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def main() -> int:
    strict = "--strict" in sys.argv
    unified = 0
    immersive = 0
    problems: list[str] = []

    print(f"{'卡':<4} {'页面':<13} {'官方骨架':<9} {'玻璃分支':<9} {'顶栏':<12} {'数据化'}")
    for code, name, rel, full_screen in CARDS:
        src = read(rel)
        if src is None:
            print(f"{code:<4} {name:<13} {'缺文件':<9}")
            problems.append(f"{code} {name}: 文件不存在 {rel}")
            continue
        shell = [k for k in OFFICIAL_SHELL if k in src]
        # 玻璃分支：页面自己判断，或经内部自带 isGlassUi 分支的壳
        # （ArchiveFeaturePage / SettingsArchivePage / SettingsScaffold）。
        glass = (
            "isGlassUi" in src
            or "ArchiveFeaturePage(" in src
            or "SettingsArchivePage(" in src
            or "SettingsScaffold(" in src
        )
        bar = (
            "官方pinned"
            if "GlassAppBar.pinned" in src
            else ("官方壳" if shell else "自绘/无")
        )
        data = (
            "是"
            if (
                "barActions:" in src
                or "barLeading:" in src
                or "GlassBarItem.icon" in src
            )
            else "—"
        )
        print(
            f"{code:<4} {name:<13} {('有' if shell else '无'):<9} "
            f"{('有' if glass else '无'):<9} {bar:<12} {data}"
        )
        for bad in FORBIDDEN:
            if bad in src:
                problems.append(f"{code} {name}: 残留自研顶栏 {bad}")
        if full_screen:
            immersive += 1
        elif shell and glass:
            unified += 1
        else:
            problems.append(f"{code} {name}: 骨架未统一")

    total = len(CARDS)
    print(
        f"\n骨架统一 {unified}/{total - immersive}（不含 {immersive} 张全屏沉浸页）；"
        f"全屏沉浸页 {immersive} 张（iOS 上本就没有顶部导航栏）"
    )
    if problems:
        print("\n需要处理：")
        for item in problems:
            print(f"  - {item}")
        return 1 if strict else 0
    print("全部通过。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
