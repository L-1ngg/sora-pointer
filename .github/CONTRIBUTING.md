# 参与穹指针开发

应用故障、指针显示问题和功能建议各有一份 Issue 表单。反馈指针问题时，请注明具体状态、应用版本和出现问题的窗口。涉及隐私或安全的问题请按[安全反馈指南](SECURITY.md)私下联系。

## 本地检查

在仓库根目录按改动范围选择命令。素材检查使用 Python 3 标准库，应用检查需要 macOS 和 Swift。两者都不会替换系统指针。

```sh
python3 .github/scripts/check-assets.py
swift run --package-path macos -c release SoraPointer check-assets
```

修改打包流程时，运行 `sh -n macos/build-app.sh` 和 `sh macos/build-app.sh version`。实际打包还需要 `cwebp`，详见[源码构建说明](../README.md#从源码构建)。

## 提交更改

- 每个拉取请求（PR）围绕一项改动，列出实际验证结果和未测试的环境。不要提交本机生成的应用包、镜像、签名材料或恢复备份。
- 修改素材时同步核对[静态清单](../art/static/cursors.json)和[动态清单](../art/motion/motion.json)。保留四档小图各自校准的点击位置，检查浅色和深色背景，在 PR 中附前后对比。新增素材请注明来源和可用范围。
- 涉及系统指针的改动，请区分窗口预览和全局启用。实机测试前确认知道如何[恢复原指针](../README.md#异常退出后恢复)，测试结束后核对恢复结果。
