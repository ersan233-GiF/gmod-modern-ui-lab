# Webstudio 导入说明

Webstudio 没有“导入 HTML 文件”的按钮，官方支持的方式是：

1. 复制带 <style> 块的 HTML。
2. 在 Webstudio 画布上直接 Ctrl+V。
3. Webstudio 会把 class 样式转成可复用的 style token，并生成可编辑组件。

## 导入源

文件：gmod-modern-ui-lab/design/webstudio-import.html

它是卡片样张的完整 HTML + CSS，已去掉脚本、舞台缩放和动画状态，保留：

- 960×540 画布
- 顶栏 / 侧栏 / 主面板 / 底栏
- 统计卡、表格卡、状态卡、对话框、Toast
- 所有 class 和 class 选择器

## 步骤

1. 用 VS Code 打开 webstudio-import.html，Ctrl+A、Ctrl+C。
2. 回到 Webstudio 项目。
3. 左侧 Navigator 选中 Body（避免粘进错误的嵌套容器）。
4. 点一下画布空白处，Ctrl+V。
5. 等待解析；如果有嵌套选择器没被导入，Webstudio 会列出跳过的 selector。

## 当前情况

我用系统剪贴板模拟粘贴时，没被 Builder 画布接收，反而把 Builder 页面搞成白屏；项目没有发布，数据应该还在。
处理：关掉白屏的两个标签，从 dashboard 重新进入项目，不要发布当前空白状态。

导入动作需要真实的剪贴板复制/粘贴事件，代码层的模拟不可靠；这一步只能由你在浏览器里按一次 Ctrl+V。
