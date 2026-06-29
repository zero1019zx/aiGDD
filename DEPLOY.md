# 部署 & 手机验收指南（DiceSpire）

目标：把工程推到 Git，**自动导出 Web 版并发布到 GitHub Pages**，得到一个网址，用**手机浏览器**打开即可竖屏试玩验收。

---

## 0. 仓库结构（重要）

请让 **仓库根目录 = 本文件夹（含 `project.godot`）**。即在 `DiceSpire/` 里执行 `git init`，这样：

```
<repo 根>/
  project.godot
  export_presets.cfg        # 已提交，CI 用它导出 "Web"
  .github/workflows/deploy.yml
  assets/  scripts/  scenes/  ...
```

> 如果你把上一级 `ai_GDD/` 当作仓库根，请把工作流里的命令加上 `--path DiceSpire`，否则 Godot 找不到 `project.godot`。

---

## 1. 推到 GitHub

```bash
cd DiceSpire
git init
git add .
git commit -m "DiceSpire MVP: 竖切片 + 同符组合 + 移动端适配"
git branch -M main
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git push -u origin main
```

## 2. 开启 GitHub Pages（一次性）

仓库页面 → **Settings → Pages → Build and deployment → Source = “GitHub Actions”**。

## 3. 触发部署

`push` 到 `main` 会自动跑 `.github/workflows/deploy.yml`：安装 Godot → 导出 Web → 发布 Pages。
在仓库 **Actions** 标签页看进度；成功后部署步骤会给出网址：

```
https://<你的用户名>.github.io/<仓库名>/
```

手机浏览器打开它即可（竖屏）。以后每次 `git push` 自动更新。

> **版本对齐**：工作流顶部 `GODOT_VERSION: 4.6.0` 要与你打开工程的 Godot 版本一致（`project.godot` 标注 4.6）。不一致就改这一行。

---

## 4. 不想用 Git？局域网快速手机自测

1. Godot 编辑器：**Project → Export → 选 “Web” 预设 → Export Project** 到某个文件夹（如 `build/web`）。
2. 在该文件夹起一个本地静态服务器：
   ```bash
   cd build/web
   python3 -m http.server 8000
   ```
3. 手机与电脑连**同一 Wi-Fi**，手机浏览器打开 `http://<电脑局域网IP>:8000`（电脑 IP 用 `ipconfig` / `ifconfig` 查）。

> 直接双击导出的 `index.html` 用 `file://` 打开**不行**（浏览器安全限制），必须经 http 服务器。

---

## 5. 想要 Android APK？

Godot 编辑器：**Editor → Manage Export Templates**（确认已下载）→ 安装 Android Build Template、配好 JDK/SDK（Editor Settings → Export → Android）→ 新建 “Android” 预设 → Export，把 APK 传到手机安装。CI 里也可加 Android 导出（需配置签名密钥），本仓库默认只做 Web，最省事。

---

## 6. 移动端适配（已内置）

- **竖屏优先**：`handheld/orientation=1`；拉伸模式 `canvas_items` + `aspect=keep_width`，按手机宽度铺满、不变形。
- **触控**：鼠标/触摸互相模拟；按钮加大了纵向内边距，便于手指点击；锁定/重投/分配都是独立按钮（无需长按）。
- **刘海/安全区**：`Main.gd` 的 `_apply_safe_area()` 按设备安全区自动留边（桌面为 0，无副作用），旋转/缩放时自动重算。
- **单线程 Web 导出**：`export_presets.cfg` 关了线程，因此**无需** COOP/COEP 跨域隔离头，GitHub Pages 这类纯静态托管即可运行。
- **音频解锁**：移动浏览器要求首次用户手势后才出声——本作所有音效都在点击后触发，点“开始爬塔”即解锁。

---

## 7. 常见问题

- **Pages 打开 404**：确认第 2 步把 Source 选成了 “GitHub Actions”；首次部署需等 Actions 跑完。
- **白屏 / 卡在加载**：多为 Godot 版本或导出模板不匹配——核对 `GODOT_VERSION` 与工程版本；看 Actions 日志里导出是否成功。
- **手机上没声音**：先点一下界面（移动端自动播放限制），之后正常。
- **Actions 报找不到 `project.godot`**：仓库根不是工程目录，见第 0 节，或给命令加 `--path`。
