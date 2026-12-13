#!/usr/bin/env bash
# 把渲染出来的截图按批次归档到交付目录。
#
# 用法：
#   flutter test test/_glass_shots_test.dart --update-goldens   # 先出图到 /tmp/shots
#   bash scripts/sync_shots.sh                                   # 再归档
#
# 目录结构（每批一个文件夹，README.md 是索引）：
#   01-壳层与导航 / 02-二级页与沉浸 / 03-Duo与多端 / 04-页面批次-A3书架 / ...
set -euo pipefail

SRC="${SHOT_SRC:-/tmp/shots}"
DEST="${SHOT_DEST:-/workspace/交付-玻璃规范迁移/截图}"

if [ ! -d "$SRC" ]; then
  echo "找不到 $SRC —— 先跑 flutter test test/_glass_shots_test.dart --update-goldens" >&2
  exit 1
fi

copy() { # copy <源文件> <批次目录> <目标文件名>
  local from="$1" batch="$2" name="$3"
  if [ ! -f "$SRC/$from" ]; then
    echo "  ! 缺少 $from（跳过）" >&2
    return 0
  fi
  mkdir -p "$DEST/$batch"
  cp "$SRC/$from" "$DEST/$batch/$name"
  echo "  ✓ $batch/$name"
}

echo "归档 $SRC → $DEST"

copy glass-home.png                 01-壳层与导航   "iPhone-首页.png"
copy glass-library.png              01-壳层与导航   "iPhone-书架.png"
copy glass-home-ipad.png            01-壳层与导航   "iPad竖屏-首页.png"

copy glass-about.png                02-二级页与沉浸 "关于页-静止.png"
copy glass-about-scrolled.png       02-二级页与沉浸 "关于页-滚动后.png"
copy glass-settings.png             02-二级页与沉浸 "设置页-静止.png"
copy glass-settings-scrolled.png    02-二级页与沉浸 "设置页-滚动后.png"

copy glass-duo-strip.png            03-Duo与多端    "Duo外屏-首页竖栏.png"
copy glass-duo-pinned.png           03-Duo与多端    "Duo外屏-二级页.png"
copy glass-duo-inner-portrait.png   03-Duo与多端    "Duo内屏竖屏-普通底栏.png"
copy glass-duo-inner-landscape.png  03-Duo与多端    "Duo内屏横屏-压缩竖栏.png"
copy glass-library-ipad-rails.png   03-Duo与多端    "iPad横屏-侧栏.png"

copy glass-library.png              04-页面批次-A3书架 "书架-顶部收敛后.png"

copy glass-search.png               05-页面批次-D3搜索 "搜索页.png"

copy glass-mine.png                06-页面批次-G与C "我的.png"
copy glass-band-rpk.png            06-页面批次-G与C "手环安装包工具.png"
copy glass-statistics.png          06-页面批次-G与C "阅读统计.png"
copy glass-cached-books.png        06-页面批次-G与C "缓存书籍.png"

copy glass-player.png              07-页面批次-C3播放器与D4详情 "播放器-控制条玻璃化.png"
copy glass-detail.png              07-页面批次-C3播放器与D4详情 "图书详情.png"
copy glass-duo-detail.png          07-页面批次-C3播放器与D4详情 "图书详情-Duo外屏-竖栏.png"
copy glass-duo-inner-detail.png    07-页面批次-C3播放器与D4详情 "图书详情-Duo内屏竖屏.png"

copy glass-audio.png              08-页面批次-全站顶栏官方化 "听书页.png"

echo "完成。共 $(find "$DEST" -name '*.png' | wc -l) 张。"
