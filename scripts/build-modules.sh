#!/bin/sh
# build-modules.sh —— 同源编译并打包驱动模块
#
# 用法：在内核源码树根目录执行。
# 铁律：modules 与 bzImage 同一条命令、同一编译器、同一源码树一次完成。

set -e

CC_WRAP="${CC_WRAP:-/root/cc-std11}"
RELEASE="$(cat include/config/kernel.release 2>/dev/null || echo unknown)"

echo "==> 同源编译内核模块"
make CC="$CC_WRAP" HOSTCC="$CC_WRAP" modules

echo "==> 统计模块数量"
COUNT=$(find . -name "*.ko" | wc -l)
echo "    共 $COUNT 个 .ko"

echo "==> 打包"
find . -name "*.ko" -print0 \
  | tar -czf "modules-${RELEASE}.tar.gz" --null -T -

echo "==> 完成：modules-${RELEASE}.tar.gz"
ls -la "modules-${RELEASE}.tar.gz"
