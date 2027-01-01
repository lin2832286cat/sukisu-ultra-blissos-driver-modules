# 构建过程（完整版）

> 这 3562 个 `.ko` 驱动模块如何从内核源码树同源编译出来的完整流程。

---

## 1. 环境准备

| 项 | 值 |
|---|---|
| 内核源码树 | `kernel-gloria`（BlissOS 16.9.7 的 `6.1.112-gloria-xanmod1`） |
| 编译器 | gcc（本项目用 gcc-15）+ `cc-std11` 包装器（强制 gnu11） |
| Root 集成 | SukiSU Ultra（nongki 分支） |

---

## 2. 集成 SukiSU Ultra

```sh
# 非 GKI 内核使用 nongki 分支
curl -LSs "https://raw.githubusercontent.com/SukiSU-Ultra/SukiSU-Ultra/main/kernel/setup.sh" | bash -s nongki
```

---

## 3. 内核配置（defconfig）

追加 SukiSU 相关配置：

```
CONFIG_KSU=y
CONFIG_KSU_MANUAL_HOOK=y   # 非 GKI 手动 hook
CONFIG_KPROBES=y
CONFIG_KALLSYMS=y
CONFIG_KALLSYMS_ALL=y      # KPM 需要
```

> 关键：SukiSU 主号显式钉 41049（Kbuild 算式 fallback 陷阱）。

---

## 4. 同源编译（一条命令）

**这是「同源」的核心**——`bzImage` 与 `modules` 必须同一条命令、同一编译器、同一源码树一次完成：

```sh
make CC=/root/cc-std11 HOSTCC=/root/cc-std11 bzImage modules
```

- `modules` 目标会编译出全部 `.ko` 模块；
- 与 `bzImage` 同源，模块 `module_layout` CRC 与内核**天然一致**。

**铁律**：
1. 不要把 `=m` 全转 `=y`（保持 3375 `=m` / 2624 `=y`）；
2. `uname` 锁 `6.1.112-gloria-xanmod1` 零偏差。

---

## 5. 收集与打包

```sh
cd kernel-gloria
find . -name "*.ko" -print0 \
  | tar -czf modules-6.1.112-gloria-xanmod1.tar.gz --null -T -
```

结果：3562 个 `.ko`（89.5 MB）→ tar.gz（46.2 MB）。

---

## 6. 校验

```sh
# 模块数量
find . -name "*.ko" | wc -l          # 期望 3562

# 模块 CRC 归零（真机）
dmesg | grep -c "disagrees about version"   # 期望 0（历史从 480 → 0）
```

---

## 为什么必须同源

官方 BlissOS 内核用 clang-17 编译，其 3645 个官方 `.ko` 与新内核（gcc 重编 + SukiSU 改
`struct module`）的 `module_layout` CRC 不匹配 → 480 条 `disagrees` → i915 拒载 → 卡 logo。

同源自编后，模块与内核 CRC 一致，**不需要 `insmod_force` 强载**，驱动正常加载。
