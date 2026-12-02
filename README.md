# 夜上海麻將會所(Godot 4)

**線上玩:https://taiwanape.github.io/mahjong-club/**

台灣十六張麻將,含成熟、曖昧內容(無裸露),角色均為虛構成年人。18 歲以上適用。
插圖以 AI 生成(Codex imagegen);字型為開源 Noto。

- 胡牌增加好感度(放槍者 +2、自摸各 +1;該局用過自動代打不計),3 / 8 分解鎖造型。
- 可換素材(僅桌面版):檔案放 `custom/`,命名見 `scripts/cast.gd` 檔頭;不會上傳或匯出。
- 測試:`godot --headless --path . -s res://tests/run_tests.gd`、`res://tests/cast_test.gd`
- 更新網頁版:`godot --headless --path . --export-release Web docs/index.html`
