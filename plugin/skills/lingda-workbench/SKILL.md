---
name: lingda-workbench
description: 用本机灵搭工作台新建项目、采用模板、返修镜头和导出。
---

新版默认进入可视化剪辑台。用工作台返回的地址打开已选项目，再读取当前焦点和版本；镜头选中信息优先取该项目的最近焦点。用 lingda_project_list 查项目，lingda_template_list 查模板。新项目用 lingda_project_create。素材只从客户明确授权的本机工作目录登记，先 lingda_media_available，再 lingda_media_import。现有模板用 lingda_template_apply，按顺序传当前项目已有的视频素材标识。用 lingda_project_read 拿真实镜头 ID 与当前版，再 lingda_shot_patch；未知结果按原项目与请求号调用 lingda_task_get。先 lingda_export_submit，再按同一项目同一版本查询 lingda_export_status；四件套逐个核验后才交付。默认旧调用仍走固定 A；干净客户安装需要先建项目。不要把排队、未知或旧成片称作本版完成。

## 首次启动后主动引导

安装成功后，先说清启动状态和打开地址，再主动给出 **3 步新手上手引导**。请提供完整口令，让用户直接复制，提醒把示例目录换成自己的素材目录。

安装、更新或启动成功后，优先在 Codex 内置浏览器（网页预览 / IAB）打开脚本输出的地址。内置浏览器不可用时只提供地址，用户明确要求外置浏览器时才用 `-OpenExternalBrowser`。

新建、保存、导出只需有效月卡。保留用户已有的 Codex 登录方式，有效的旧卡可以继续使用。

1. 「帮我用日常口播模板建一个新项目，素材在我选的『我的素材』文件夹」。05「模板与规则」有 4 套现成模板，点「新建」或「打开」进入全屏画布。
2. 「把第 2 个镜头改短 2 秒、声音调大一点」。03「创作台」可以看实时预览并返修。
3. 「导出同版四件套」。04「发布与复盘」可拿到成片、封面、标题和工程。

补充两句。右上「设置」和左侧底部主题卡片可切三色。用户以后说「帮我更新灵搭工作台」，就在原目录按安装说明更新，保留 `data/` 和项目。

## 客户需要额外工具时

引导客户打开「设置 → 工具下载」并查看各组件的说明和安装状态。只有在客户明确选择组件或全量安装后才开始下载。已安装的组件应先检查可用性。更新时保留原项目目录和 data/toolpacks。动效渲染的使用条件请参阅下载入口中的官方许可。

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

收到“拆参考片”“转写”或“做代码动效”时，先读取本机工作台实际地址下 GET /api/tool-downloads。检查对应的 analysis、speech 或 motion 是否就绪。未就绪时指向设置页对应包并说明页面显示的下载量。客户已要求安装时，可在同一受信本机页面通过安装按钮提交并轮询；状态显示成功后再调用对应命令。
