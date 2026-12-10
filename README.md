# 设备检测 (DeviceKit)

iPhone 硬件实时监测 App：CPU 占用、内存、存储、电池、网速、温度估算、充电功率估算、设备信息，桌面/锁屏小组件，灵动岛实时活动。

- 显示名：设备检测（桌面不带版本号）
- Bundle ID：com.shidongliang.devicekit
- 版本：1.0.0 build 1
- iOS 17.0+，Swift 5.0，SwiftUI
- 无第三方依赖，无广告，无统计

## 功能（1.0.0 核心监测版）

### 监控 tab（1 秒刷新，60 点历史曲线）
- CPU 占用：mach `host_statistics`，用户/系统/空闲占比
- 内存：mach `host_statistics64`，已用/空闲/总量
- 存储：FileManager 卷容量，已用/可用/总量
- 电池：UIDevice 电量/充电状态/低电量模式，ProcessInfo 散热状态
- 网速：getifaddrs 统计 en0（Wi-Fi）与 pdp_ip0（蜂窝）字节数，上下行速度、本节流量、峰值、外网 IP（api.ipify.org，失败不影响）
- 温度：**估算值**（见下）
- 充电功率：**估算值**（见下）
- 设备信息：型号、芯片、系统版本、屏幕分辨率/PPI、内存、运行时间

### 设备 tab
型号、硬件标识、芯片、系统版本、屏幕、内存、存储、电池、网络等全部设备信息。

### 小组件
桌面小/中/大 + 锁屏（圆形/矩形/行内）：CPU、内存、电池、存储、温度估算、运行时间。小组件直接用同样的 mach / FileManager / UIDevice 接口读数，不用 App Groups（自签名无法使用）。

### 灵动岛实时活动
监控页一键开启/停止，灵动岛和锁屏显示 CPU / 温度 / 网速。

## 两个诚实说明

1. **温度是估算，不是硬件读数。** iOS 不向第三方 App 开放硬件温度传感器，任何第三方 App 都读不到真实温度。本 App 以 32℃ 为基准，结合 CPU 负载、充电状态、屏幕亮度、运行时长推算，界面上处处标注“估算”，仅供参考。
2. **充电功率也是估算。** iOS 没有公开的充电功率接口，本 App 根据充电时电量上升速度与本机电池容量推算，需充电几分钟后才有稳定数值，仅供参考。

## 1.1 版计划（本版不做）
- 工具 tab：18 个工具（手电筒、触感反馈、多点触控、移动轨迹、Ping、Telnet、SSH、二维码生成器、分贝仪、密码生成器、指南针、GPS、陀螺仪、磁力计、气压计、高度计、距离传感器、网速测试）
- 画中画悬浮监测

## 构建

GitHub Actions（macos-26，xcodebuild，未签名 IPA）：

```bash
bash scripts/verify-clean.sh   # 先检查
bash scripts/build-ipa.sh      # 构建 + 打包 build/DeviceKit-unsigned.ipa
```

也可以推送 `v*` tag 或在 Actions 里手动触发 `.github/workflows/build-ipa.yml`。

IPA 未签名，用 Sideloadly / AltStore 自签安装。

## 源码结构

```
DeviceKit/                  # 主 App（fileSystemSynchronizedGroups 自动包含）
  DeviceKitApp.swift        # @main 入口
  ContentView.swift         # Tab：监控 / 设备
  MonitorView.swift         # 监控页 + 60 点历史曲线
  DeviceInfoView.swift      # 设备信息页
  Monitor/
    SystemMonitor.swift     # mach CPU/内存、存储、电池、网速统计
    TemperatureEstimator.swift
    ChargingEstimator.swift
    DeviceInfo.swift         # 型号/芯片/屏幕/PPI 查表
    LiveActivityManager.swift
  Shared/
    FormatHelpers.swift
  Assets.xcassets/
  LaunchScreen.storyboard
DeviceKitWidget/            # Widget extension
  DeviceKitWidget.swift     # 桌面/锁屏小组件 + 灵动岛 UI
  LiveActivityAttributes.swift  # 与主 App 共享的 Activity 定义
  Info.plist
DeviceKit.xcodeproj/
scripts/
  build-ipa.sh
  verify-clean.sh
.github/workflows/build-ipa.yml
```
