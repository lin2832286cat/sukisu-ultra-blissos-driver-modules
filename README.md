# SukiSU Ultra BlissOS 驱动模块

BlissOS 16.9.7（Android 13，非 GKI 内核 `6.1.112-gloria-xanmod1`）的**同源自编驱动模块集**，
共 **3562 个 `.ko`**，与 [sukisu-ultra-blissos-kernel](https://github.com/lin2832286cat/sukisu-ultra-blissos-kernel) 配套使用。

> 说明：`.ko` 是可加载内核模块，其中约 75% 为硬件驱动（drivers/ + sound/），故称「驱动模块」；
> 另有约 25% 为文件系统（fs/）、网络协议（net/）、加密（crypto/）等非驱动模块。
> 注意区别于「固件」（firmware，加载到硬件的二进制），本仓库不含固件。

---

## 1. 内容

| 项 | 值 |
|---|---|
| 模块数量 | **3562 个 `.ko`** |
| 原始总大小 | 约 89.5 MB |
| 存放方式 | 直接放仓库 `kernel/` 目录（**单文件可获取**）+ tar.gz 打包下载 |
| 内核版本 | 6.1.112-gloria-xanmod1 |

**按目录分布（top 15）**：

| 目录 | 数量 | 说明 |
|---|---|---|
| drivers/media | 593 | 媒体/采集设备驱动 |
| drivers/net | 410 | 网络驱动（含无线/有线） |
| sound/soc | 366 | SoC 音频 |
| drivers/hwmon | 206 | 硬件监控 |
| drivers/iio | 205 | 工业 I/O 传感器 |
| drivers/input | 198 | 输入设备 |
| drivers/hid | 128 | HID 人机接口 |
| drivers/platform | 112 | 平台设备 |
| drivers/usb | 105 | USB 设备 |
| sound/pci | 72 | PCI 音频 |
| 其他 | 1367 | 其余各类（i2c/video/gpio/power 等） |

---

## 2. 作用（为什么必须同源自编）

**问题背景**：官方 BlissOS 16.9.7 内核用 clang-17 编译，其 3645 个官方 `.ko` 模块与新内核
（gcc 重编 + SukiSU 补丁改了 `struct module`）的 `module_layout` CRC 不匹配，报 **480 条**
`disagrees about version`，导致 i915 等关键驱动拒载 → SurfaceFlinger 无显示器 → 卡 logo。

**本模块集的作用**：与内核**同一源码树、同一编译器、同一条命令**编译，CRC 天然一致，
`disagrees about version` 从 **480 → 0**，i915 正常接管显示。

> 关键：模块必须与内核**同源**，不可混用官方模块 + `insmod_force` 强载（那会掩盖 CRC 失配，埋下隐患）。

---

## 3. 开源协议

- 内核模块遵循 **GPL-2.0-only**（Linux 内核的许可，in-tree 模块继承）；
- 完整文本见 [LICENSE](LICENSE)。

---

## 4. 实际用途

配套 [sukisu-ultra-blissos-kernel](https://github.com/lin2832286cat/sukisu-ultra-blissos-kernel) 的
`kernel.img`（Release 资产）使用：

1. 解包 `modules-6.1.112-gloria-xanmod1.tar.gz`；
2. 把 `.ko` 模块替换进 BlissOS 系统镜像的模块目录（`/system/lib/modules/` 对应位置）；
3. 刷入系统，模块即可被内核正确加载（CRC 一致，无需 `insmod_force`）。

**适用场景**：BlissOS 16.9.7（20241011 构建）定制版，配合 SukiSU Ultra 内核使用。

---

## 5. 兼容性说明（重要）

**这些模块绑定的是「内核」，不是「Android 版本」。**

### 为什么

内核加载 `.ko` 时做两个校验（`init_module` 机制）：

| 机制 | 校验什么 |
|---|---|
| vermagic | 内核版本字符串（如 `6.1.112-gloria-xanmod1 SMP`） |
| module_layout CRC | `struct module` 结构（取决于编译器 + 内核配置 + struct 定义） |

所以模块能否加载，取决于**内核版本号 + 编译器 + 配置**是否一致，与 Android 用户空间版本无关。

### 理论 vs 实际

| 场景 | 能否加载 |
|---|---|
| 同一内核 `6.1.112-gloria-xanmod1`（同编译配置），哪怕 Android 是 12 / 14 | ✅ 能 |
| 不同内核（5.15 / 6.6，或同版本但不同编译器/配置） | ❌ 不能（vermagic / CRC 不匹配） |

### 结论

严格说是「绑定 BlissOS 16.9.7 的内核 `6.1.112-gloria-xanmod1`」，不是「Android 13」。
只因 Android 13 的 BlissOS 16.9.7 恰好用这个内核，**实际效果上 ≈ 只能用于 BlissOS 16.9.7**。

若要用在其他 Android 版本的系统，前提是那个系统跑**完全相同的内核**
（同版本 + 同编译器 + 同配置），否则一样会 CRC 失配拒载。

---

## 6. 下载

两种获取方式：

1. **单文件获取**：直接在仓库 `kernel/` 目录浏览，按需下载某个 `.ko`（如 `kernel/drivers/net/xxx.ko`）；
2. **整体下载**：Release 的 `modules-6.1.112-gloria-xanmod1.tar.gz`（46.2 MB，解包即完整模块集）。

---

## 7. 目录结构

```
sukisu-ultra-blissos-driver-modules/
├── README.md                    # 本文件
├── LICENSE                      # GPL-2.0-only
├── kernel/                      # ★ 3562 个 .ko（保留内核源码树目录结构，支持单文件获取）
│   ├── drivers/                 #   硬件驱动（media/net/hwmon/iio/input/hid/usb 等）
│   ├── sound/                   #   音频
│   ├── fs/                      #   文件系统
│   ├── net/                     #   网络协议
│   ├── crypto/                  #   加密
│   └── ...                      #   arch/lib/virt 等
├── scripts/
│   └── build-modules.sh         # 同源编译 + 打包脚本
└── docs/
    └── build.md                 # 详细构建过程
```

## 8. 文档

- [构建过程](docs/build.md) — 从内核源码树到 3562 个 .ko 的完整流程

## 9. 关联仓库

- [sukisu-ultra-blissos-kernel](https://github.com/lin2832286cat/sukisu-ultra-blissos-kernel)（内核）
- [BlissOS 16.9.7 Next](https://github.com/lin2832286cat/BlissOS-16.9.7-Next)（项目主页）
- [bliss-base](https://github.com/lin2832286cat/bliss-base)（启动底座）
