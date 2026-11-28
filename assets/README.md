# assets

站点样式审核资产。本目录下的截图全部由脚本自动生成，**请勿手工编辑**；修改样式请改 `front/` 下的模板，然后重新生成。

## screenshots/

页头（`front/header.html`）与页尾（`front/footer.html`）在明亮/暗黑主题下的渲染截图：

| 文件 | 内容 |
|---|---|
| `header-light.png` | 页头 · 明亮主题 |
| `header-dark.png` | 页头 · 暗黑主题 |
| `footer-light.png` | 页尾 · 明亮主题 |
| `footer-dark.png` | 页尾 · 暗黑主题 |

重新生成（需要本机装有 Chrome 或 Edge，使用无头模式，无需其他依赖）：

```bash
just screenshots
```

指定浏览器可执行文件：

```bash
SOLINBLOG_BROWSER=/path/to/chrome just screenshots
```

截图直接渲染当前 `front/*.html` 模板（2x 分辨率，1280px 视口宽度），模板改动后重跑命令即可保持同步。
