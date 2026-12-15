# 途标 Waymark

把课程、练习和项目作业排成一条能随时接着走的学习路线。打开 Waymark，就能看到上次学到的小节、这一节要做的事，以及完成后能解锁的内容。无需账号，进度保存在本机。

**[下载 Windows x64](https://github.com/FisherGoGo/Waymark/releases/download/v1.5.2/Waymark-1.5.2-Windows-x64.zip)**　·　**[下载 Android APK](https://github.com/FisherGoGo/Waymark/releases/download/v1.5.2/Waymark-1.5.2-Android.apk)**　·　[v1.5.2 发布说明](https://github.com/FisherGoGo/Waymark/releases/tag/v1.5.2)　·　[SHA-256 校验值](https://github.com/FisherGoGo/Waymark/releases/download/v1.5.2/SHA256SUMS.txt)

![Waymark 总览，左侧是下一节课，右侧是课程目录，下方是阶段进度和待办](previews/focus/overview.png)

## 安装和升级

| 平台 | 安装方法 |
| --- | --- |
| Windows x64 | 解压整个 ZIP，进入 `Waymark` 文件夹，双击 `waymark.exe`。保留同目录的 DLL 和 `data` 文件夹。升级时关闭旧版，将新版解压到新目录即可。 |
| Android 7.0 及以上 | 下载通用 APK 后安装。支持 ARM64、ARMv7 和 x86_64。应用包名为 `dev.waymark.waymark`。 |

> **Android 正式版可以直接更新。** 如果用的是早期调试签名的测试包，请先在旧版打开「设置 → 导出完整档案 JSON」，确认文件已保存到应用外，再卸载测试包并安装新版。在新版选择「设置 → 选择备份文件 → 比较与恢复」。

**已经在用 Waymark？** 更新会保留本机原有项目、进度和待办。想体验新示例，可在「项目管理」点击「添加示例路线 · 城市摄影入门」。手机端点击顶部项目名称，选择「管理全部计划」。

## 从一节课开始

1. **开始学习。** 内置的「城市摄影入门」分为街角观察、照片编排和制作个人影集三个阶段。从总览点击「开始学习」，第一节只需一只杯子和一扇窗。你也可以从路线目录打开任意小节。
2. **完成并继续。** 工作台会切到下一节，同时更新关联待办。误点后可在 5 秒内撤销。下次打开时，点击「继续学习」回到上次的位置。
3. **选一个目标。** 例如在「路线」中找到「街角三联照」，先「预览路径」，再「设为目标并查看路径」。依赖图会显示相关课程和作业。点击「显示全图」可以查看其他方向，目标仍会保留。
4. **安排计划。** 把小节加入计划，或自行添加待办。想暂时换个方向时，在工作台点击暂停，保留进度和待办。回到总览即可恢复推荐。

![设定「街角三联照」为目标后，依赖图只显示相关课程与作业](previews/focus/goal.png)

[课程详情](previews/focus/details.png) · [桌面工作台](previews/focus/study.png) · [手机工作台](previews/focus/phone.png)

每个项目单独记录学习位置。有目标时，推荐优先考虑仍需学习的目标路径。路径内有效的未完成断点排在前面，接着考虑高优先级待办、前置条件、阶段与正在学习的内容。已完成或跳过的课程满足前置条件。暂停目标后，其他课程可以继续获得推荐。

| Windows 快捷键 | 操作 |
| --- | --- |
| `Ctrl + K` | 在主界面搜索未归档项目中的课程、小节、资料和验收步骤 |
| `Alt + ←` / `Alt + →` | 在工作台切换相邻小节 |
| `Ctrl + O` | 优先打开本节资料 |
| `Esc` | 退出专注模式 |

## 导入自己的学习路线

打开「项目管理 → Markdown 大纲快速导入」。填写项目名称，粘贴下方大纲，或点击「填入示例」，核对预览后导入。

```markdown
# 阶段 01 窗边静物
> 阶段重点：观察光线和影子的变化
> 阶段产出：一组同一件物品的对照照片

## [课程] 观察光线
> 必学：光的方向、影子的边缘
> 练手：在窗边用同一个杯子拍两张照片
- 比较明暗 | 拍一张晴窗下的杯子，再隔着薄窗帘拍一次
- 改变机位 | 分别从侧面和背光方向拍摄

## [作业] 窗边双联照
> 目标：用两张照片表现光线的变化
> 前置：观察光线
- 并排选片 | 选两张照片放在一起 | 杯子的位置一致，投影的边缘有明显区别
```

一级标题定义阶段，二级标题定义课程或作业。列表项的竖线分隔标题、学习重点或操作，以及作业验收标准。前置名称与课程标题保持一致，多个名称用逗号分隔。可在标题中加入 `[选学]` 或 `[选做]`。

## 备份、分享和换设备

| 目的 | 在哪里操作 | 文件包含什么 |
| --- | --- | --- |
| 换设备、恢复进度 | 设置 → 导出完整档案 JSON | 所有项目、大纲、进度、待办、个人记录和设置 |
| 分享课程结构 | 项目管理 → 另存为 JSON | 单个项目的大纲，不含个人进度 |
| 整理学习成果 | 总览 → 学习档案 → 导出 Markdown | 阶段目标、学习进度、验收标准、自评、资料和个人记录 |

**在另一台设备上**，打开「设置 → 选择备份文件 → 比较与恢复」。默认保留本机内容。选择「采用传入版本」只替换指定项目，也可选择「另存副本」保留两份。只有开启「覆盖完整档案」才会替换全部项目和设置。使用桌面端「跨设备传递进度」时，同步文件夹由你管理，每次手动写入独立版本，不会自动合并或清理。

- Windows 默认写入 `%LOCALAPPDATA%\Waymark\waymark_store.json`。Android 使用应用专属目录。设置页显示实际路径。
- 首次修改、距上次备份满 15 分钟后的下一次修改，以及替换大纲、重置或恢复前，会备份旧版本。最近 5 份可从「设置 → 自动备份与恢复」预览。
- 支持读取 v1 档案，保存为 v2。旧 Web 版用户可在原浏览器导出完整 JSON 后迁移。
- JSON 和 Markdown 都是明文。请把完整档案放在可信位置，卸载应用或清除数据前另存备份。分享问题截图时请遮挡个人记录和本机路径。

## 从源码运行

本版使用 Flutter 3.50.1、Dart 3.14.0。Windows 构建需要 Visual Studio 的「使用 C++ 的桌面开发」工作负载和可用的插件符号链接。Android 构建需要 Android SDK、NDK 和兼容的 JDK。

```powershell
git clone https://github.com/FisherGoGo/Waymark.git
cd Waymark
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter run -d windows
```

<details>
<summary>构建 Windows ZIP 和 Android 签名 APK</summary>

Windows 在 PowerShell 中执行以下命令。打包脚本会读取 `pubspec.yaml` 的版本号并加入所需的 x64 运行库。

```powershell
flutter build windows --release --no-pub
.\tool\package_windows.ps1
```

原始输出在 `build/windows/x64/runner/Release`，压缩包在 `dist/`。

Android 调试可直接用 `flutter run`。发布时请使用自己的密钥库，将下列字段保存为仓库外的 `key.properties`。相对路径从配置文件所在目录解析，密钥和密码均应妥善备份。

```properties
storeFile=waymark.p12
keyAlias=waymark
storePassword=REPLACE_WITH_STORE_PASSWORD
keyPassword=REPLACE_WITH_KEY_PASSWORD
```

```powershell
$env:WAYMARK_KEY_PROPERTIES = "D:\signing\key.properties"
flutter build apk --release --no-pub
```

也可以使用已被 Git 忽略的 `android/key.properties`。APK 输出到 `build/app/outputs/flutter-apk/app-release.apk`。在 Windows 上遇到 Kotlin 增量缓存跨盘报错时，可在同一终端设置 `$env:GRADLE_OPTS="-Dorg.gradle.project.kotlin.incremental=false"` 后重试。

</details>

[路线图与验证记录](ROADMAP.md) · [提交问题](https://github.com/FisherGoGo/Waymark/issues)
