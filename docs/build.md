# 构建过程（详细因果链版）

> 本文不只讲「怎么做」，更讲「**为什么这么做**」——每一步的决策，都对应一个实际遇到过的问题。
> 最后用「完整因果链」把过程、问题、结论串成一条线，保证前后一致。

---

## 0. 总览：一条主线，三个关键决策

构建这 3562 个驱动模块，本质是解决**一个核心矛盾**：

> 官方内核用 clang-17 编译，但我们要往内核里塞 SukiSU（会改 `struct module`），
> 一旦改了内核，官方那 3645 个 `.ko` 就和新内核「对不上」→ 驱动拒载 → 卡 logo。

围绕这个矛盾，产生了三个关键决策：

1. **换编译器**（clang → gcc）→ 引出 cc-std11 包装器；
2. **集成 SukiSU**（非 GKI → nongki 分支 + 手动 hook）；
3. **同源编译**（一条命令 `bzImage modules`，模块自己编，不混用官方）。

下面逐步展开，每一步都标出「为什么」。

---

## 1. 环境与工具链（为什么用 gcc + cc-std11）

### 1.1 为什么换编译器（clang-17 → gcc）

- **官方内核**是 `jack@orion` 用 **clang-17.0.4**（Android 预编译工具链 r498229b）编译的；
- **我们重编**时用的是 **gcc**（WSL 环境默认工具链）。

这一步本身没问题，但它埋下了「模块 CRC 失配」的种子（见 §4.1）——编译器不同，
`module_layout` 的 CRC 就不同。

### 1.2 为什么需要 cc-std11 包装器（gcc-15 的 gnu23）

**遇到的问题**：用 gcc-15 编译内核，`arch/x86/realmode/rm`、`boot/compressed`、`efi/libstub`
三处**编译失败**。

**为什么**：gcc-15 把默认 C 标准从 gnu17 升级到了 **gnu23**，`false`/`bool` 被当成关键字，
与内核源码里用作标识符的 `false`/`bool` 冲突。

**解决**：`scripts/cc-std11` 包装器，强制 `-std=gnu11`：

```sh
exec "${REAL_CC:-gcc}" -std=gnu11 "$@"
```

**结论**：编译通过，三处失败消除。

---

## 2. 集成 SukiSU Ultra（为什么 nongki 分支 + 手动 hook）

### 2.1 为什么用 nongki 分支

- BlissOS 16.9.7 是**非 GKI 内核**（`6.1.112-gloria-xanmod1`）；
- SukiSU Ultra 的 `main` 分支**不支持非 GKI 设备构建**，必须用 `nongki` 分支。

### 2.2 为什么用「手动 hook」而不是 KPROBES

- KPROBES 钩子**仅 GKI 2.0（5.10+）可用**，非 GKI 内核只能用**手动 hook**；
- 需 `CONFIG_KSU_MANUAL_HOOK=y`，且钩子保护要用 `#ifdef CONFIG_KSU_MANUAL_HOOK`
  （而不是 `#ifdef CONFIG_KSU`）。

**结论**：非 GKI 上 SukiSU 集成成功。

---

## 3. 内核配置（为什么这些 CONFIG）

| CONFIG | 为什么 |
|---|---|
| `CONFIG_KSU=y` | 启用 SukiSU |
| `CONFIG_KSU_MANUAL_HOOK=y` | 非 GKI 手动 hook（见 §2.2） |
| `CONFIG_KPROBES=y` | 手动 hook 的依赖 |
| `CONFIG_KALLSYMS=y` + `CONFIG_KALLSYMS_ALL=y` | 非 GKI 使用 KPM 需要 |

**额外注意**：SukiSU 主号须显式钉 **41049**。原因是 Kbuild 里
`KSU_VERSION := $(if $(LOCAL_COUNT), expr 40000 + $(LOCAL_COUNT) - 2815, 13000)`，
`LOCAL_COUNT` 取不到就 fallback 成 `13000`（那是 SukiSU 不是 Ultra）。

---

## 4. 同源编译（核心决策）

### 4.1 为什么模块 CRC 会失配（问题的根源）

**问题现象**：刷入新内核后，画面冻在 initrd logo，`dmesg` 报
`disagrees about version of symbol module_layout` **480 条**。

**为什么**：两个原因叠加——

1. **编译器不同**：官方内核 clang-17，我们 gcc；
2. **SukiSU 改了 `struct module`**：SukiSU 补丁改动内核数据结构，`module_layout` 的 CRC 变了。

于是官方那 3645 个 `.ko`（clang-17 编的、基于未改 struct 的内核）与新内核 CRC 对不上 →
**i915 拒载** → 无 `/dev/dri/card0` → SurfaceFlinger 无显示器 → 卡 logo。

### 4.2 为什么必须「一条命令同源编译」

**解决**：`bzImage` 与 `modules` 同一条命令、同一编译器、同一源码树一次完成：

```sh
make CC=/root/cc-std11 HOSTCC=/root/cc-std11 bzImage modules
```

这样内核与模块**天然同源**，CRC 必然一致。

**结论**：`disagrees about version` 从 **480 → 0**。

### 4.3 为什么不能用 insmod_force 强载

`insmod_force` 会**绕过 CRC 校验**强行加载模块。表面上看模块加载了，但：

- 模块和内核 ABI 可能真不一致，运行时会随机崩溃；
- 掩盖了「CRC 失配」这个真正的病根。

所以用「同源编译」根治，而不是「强载」掩盖。

### 4.4 为什么不把 =m 全转 =y（全内置）

把模块全部编译进内核（`=m` 全转 `=y`）会导致：

- 互斥选项冲突、内核体积爆炸；
- 历史上实测**全内置黑屏**、可能不开机。

所以保持 `=m` 不全转 `=y`（3375 个 `=m` / 2624 个 `=y`），关键驱动（i915 等）内置作双保险。

---

## 5. 收集与打包

```sh
cd kernel-gloria
find . -name "*.ko" -print0 \
  | tar -czf modules-6.1.112-gloria-xanmod1.tar.gz --null -T -
```

**结果**：3562 个 `.ko`（89.5 MB）→ tar.gz（46.2 MB）。

---

## 6. 校验（结论一致性验证）

| 验证项 | 命令 | 期望 |
|---|---|---|
| 模块数量 | `find . -name "*.ko" \| wc -l` | 3562 |
| 模块 CRC | `dmesg \| grep -c "disagrees about version"` | 0（历史 480 → 0） |
| 显示接管 | `ls /dev/dri/card0` | 存在（i915 正常） |

---

## 7. 完整因果链总结

```
换编译器 clang→gcc
  └─ 引出 gcc-15 gnu23 编译失败 → cc-std11 包装器（强制 gnu11）
        └─ 编译通过

集成 SukiSU（改 struct module）
  └─ 非 GKI → nongki 分支 + 手动 hook（CONFIG_KSU_MANUAL_HOOK=y）
        └─ SukiSU 集成成功

「换编译器」+「SukiSU 改 struct」叠加
  └─ 模块 CRC 失配（480 条 disagrees）→ i915 拒载 → 卡 logo
        └─ 同源编译（一条命令 bzImage modules）→ 480 → 0
        └─ 拒绝 insmod_force（掩盖病根）+ 拒绝全内置（黑屏）

最终成果：
  · 内核 6.1.112-gloria-xanmod1 编译成功
  · 3562 个 .ko 与内核 CRC 一致
  · i915 正常接管显示，系统不再卡 logo
```

**结论一致性**：文档里每一处「为什么」都能回溯到一次实际遇到的问题，每一次「解决」都对应一个可验证的结论（编译通过 / 480→0 / i915 正常），与最终成果一致。
