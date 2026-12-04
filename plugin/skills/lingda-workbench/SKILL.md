---
name: lingda-workbench
description: 用本机灵搭工作台新建项目、采用模板、返修镜头和导出。
---

先读取项目与版本。用 lingda_project_list 查项目，lingda_template_list 查模板。新项目用 lingda_project_create。素材只从客户明确授权的本机工作目录登记，先 lingda_media_available，再 lingda_media_import。现有模板用 lingda_template_apply，按顺序传当前项目已有的视频素材标识。用 lingda_project_read 拿真实镜头 ID 与当前版，再 lingda_shot_patch；未知结果按原项目与请求号调用 lingda_task_get。先 lingda_export_submit，再按同一项目同一版本查询 lingda_export_status；四件套逐个核验后才交付。默认旧调用仍走固定 A；干净客户安装需要先建项目。不要把排队、未知或旧成片称作本版完成。

## 首次启动后主动引导

安装成功后，先说清启动状态和打开地址，再主动给出 **3 步新手上手引导**。请提供完整口令，让用户直接复制，提醒把示例目录换成自己的素材目录。

安装、更新或启动成功后，优先在 Codex 内置浏览器（网页预览 / IAB）打开脚本输出的地址。内置浏览器不可用时只提供地址，用户明确要求外置浏览器时才用 `-OpenExternalBrowser`。

1. 「帮我用日常口播模板建一个新项目，素材在我选的『我的素材』文件夹」。05「模板与规则」有 4 套现成模板，点「新建」或「打开」进入全屏画布。
2. 「把第 2 个镜头改短 2 秒、声音调大一点」。03「创作台」可以看实时预览并返修。
3. 「导出同版四件套」。04「发布与复盘」可拿到成片、封面、标题和工程。

补充两句。右上「设置」和左侧底部主题卡片可切三色。用户以后说「帮我更新灵搭工作台」，就在原目录按安装说明更新，保留 `data/` 和项目。
