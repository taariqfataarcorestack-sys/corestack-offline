# Corestack Offline

[English](README.md) · 简体中文

Corestack Offline 是一个基于 Flutter 构建、优先本地存储的跨平台 LLM
聊天客户端，可连接托管模型和本地模型，并提供对话、文件和工作区工具。

## 功能

- 连接托管模型服务及兼容 OpenAI API 的服务。
- 支持本地模型发现与对话。
- 提供工作区、工具、MCP 集成和对话记忆。
- 数据保存在本地，并支持兼容存储上的备份。
- 支持 Android、iOS、macOS、Windows 和 Linux。

具体功能取决于运行平台和配置的服务提供商。

## 从源码运行

需要 Flutter 3.50.3 或更高版本、Dart 3.12.1 或更高版本，以及目标平台所需的原生开发工具链。

```sh
flutter pub get
flutter run
```

## 开发检查

```sh
dart format lib test integration_test tool
dart analyze --fatal-infos lib test integration_test tool
flutter test
```

## 许可证与声明

本应用根据 GNU Affero General Public License 第 3 版发布，详见
[`LICENSE`](LICENSE)。仓库包含改编或随附的开源组件；重新分发时请保留其声明。
详见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)、`dependencies/` 和各平台的 `NOTICE` 文件。
