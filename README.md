# 灵搭工作台 · Windows x64

安装脚本会从 GitHub Release 获取灵搭运行组件，并从 Gyan 官方发布处获取缺失的 FFmpeg 和 ffprobe。首次安装需要联网。

1. 打开 Codex，把这个仓库链接发给它。
2. 说“下载、安装并启动灵搭工作台”。安装脚本会自动下载和验证运行组件。
3. 页面有黑金激活窗时，在网页输入你的月卡激活码。费用面板能查看有效天数、点数和当前作品消耗。激活码留在网页里。

请让 Codex 在内置网页预览打开安装脚本输出的地址。安装、更新和再次启动默认沿用内置预览。只有主动选用 `-OpenExternalBrowser` 时，脚本才会打开系统浏览器。

本地制作只需有效月卡。工作台沿用客户已有的 Codex 登录方式，无需登录任何指定中转。已有项目仍可浏览。

新版默认进入可视化剪辑台。选择项目后，镜头、时间轴和成片预览联动。剪辑台和灵动画布共用项目；画布可以添加组件、连线和另存模板。设置里可以查看月卡和下载工具。

更新时对 Codex 说“在原目录把灵搭工作台更新到最新版，保留我的项目和素材”。

新安装默认开启每日更新。电脑开机且 Windows 用户已登录时，任务按本机时间凌晨 3 点检查公开正式版。工作台停用时可后台更新，下次打开就能用新版。工作台运行或安装目录有本地代码修改时会暂缓，不会自动重启。以前装好的用户需要先手动更新一次。

想关闭时，可以对 Codex 说“关闭灵搭工作台每日更新”。关掉后仍可以随时手动更新。

打开「05 模板与规则」可找到四套入门画布。选好模板、登记自己的素材后，回「03 创作台」开工。

安装遇到提示时，把最后一段中文发给 Codex 或交付方。登录信息和卡密请留在自己电脑。

## 授权与月卡

打开右上角「设置」→「授权与月卡」。如果需要绑定电脑，从这里复制机器码交给发卡方。收到卡密后粘贴到页面并激活。卡密只输入本机页面，避免贴进聊天。

到期仍可浏览本地工程和素材。已发的 LD1、LD2 卡均可直接激活，无需换卡。

初次激活请联网。之后断网最多可继续校验 24 小时，电脑时间需正常同步。

新版同时接受 LD2 短卡和原 LD1 卡。

## 可选工具下载

在工作台打开「设置 → 工具下载」。可按用途选择拆解分析、中文语音转写或动效渲染，也可安装全部标准工具。首次下载可能较久，安装完成后可在这里检查状态。基础安装和日常更新沿用原来的项目目录，额外工具在客户主动选择后下载。

当设置显示“已安装”时，可在安装目录下按客户指定文件执行这些本机命令。分析和转写的输出为 JSON。选择新的输出文件名。

```powershell
$packRoot = Join-Path (Get-Location) 'data/toolpacks'
.\tools\run-tools.ps1 -Root $packRoot -Action shots -InputFile '.\参考片.mp4' -OutputFile '.\镜头.json'
.\tools\run-tools.ps1 -Root $packRoot -Action ocr -InputFile '.\关键帧.png' -OutputFile '.\画面文字.json'
.\tools\run-tools.ps1 -Root $packRoot -Action audio -InputFile '.\配乐.wav' -OutputFile '.\音频分析.json'
.\tools\run-tools.ps1 -Root $packRoot -Action transcribe -InputFile '.\口播.wav' -OutputFile '.\带时间码台词.json'
```

动态包装提供价格牌示例。读取已安装组件的就绪记录，按客户需要复制并编辑示例 JSON 中的标题、价格和字幕，然后调用渲染器；以下命令演示用示例参数生成新 MP4。

```powershell
$motion = Get-Content -LiteralPath (Join-Path $packRoot 'ready/motion.json') -Raw -Encoding UTF8 | ConvertFrom-Json
.\tools\render-motion.ps1 -Root $packRoot -InputJson $motion.example -OutputFile '.\价格牌示例.mp4'
```

请检查命令退出码、生成文件和内容，再向客户报告。拆镜、OCR、音频分析和转写结果可以由 Codex 读取；把这些结果写回指定项目、提交正式导出是后续独立操作。
