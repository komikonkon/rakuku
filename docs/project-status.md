# Rakuku セットアップ進捗・残タスク（Living Doc）

> プロジェクトの構築状況と「あとでやる」残タスクを追跡する。完了したらチェックを入れ、
> 新しい残タスクが出たらここに追記する。クラウドセッションは毎回リセットされるため、
> 進捗の正本はこのファイル（リポジトリ）に置く。
> 関連: [要件定義書](./requirements.md) ／ [詳細設計](./design/architecture-layers.md)

- **最終更新**: 2026-12-15
- **引き継ぎ書**: [handoff.md](./handoff.md)（クラウド→ローカルセッション移行）

---

## 現在地

**フェーズ2：データ層と同期が完成 → 次は詳細画面の中身（AI 解説）と復習**（2026-12-15）

- 端末 DB（Drift）⇔ Supabase の同期（push / pull・LWW・墓石）を実装。ホーム一覧・手動追加・詳細（ブックマーク／削除）が実データで動く
- エミュレーターで確認済み：保存がサーバに届く／サーバの変更が端末に届く／オフラインで保存・削除 → 復帰後の同期でサーバに反映
- アプリの API キーは **publishable（`sb_publishable_...`）に確定**

---

## Supabase セットアップ

### ✅ 完了
- [x] プロジェクト作成（Asia-Pacific / 無料枠）
- [x] スキーマ（テーブル・UUIDv7既定・updated_atトリガ・インデックス）
- [x] RLS 有効化＋ポリシー（全テーブル）
- [x] Data API 権限付与（GRANT：keepalive=anon SELECT / アプリ各テーブル=authenticated CRUD）
- [x] keepalive テーブル＆日次ワークフロー稼働
- [x] **keepalive 恒久対策の有効化確認**（PR #1 マージ後、main で両ジョブ成功を確認済み）：2026-08-06 に GitHub の「60日無活動」で自動停止していた（12-12 に再有効化）。自己再有効化＋45日ハートビート（専用ブランチ `keepalive/heartbeat`。main は PR 必須ルールのため）を追加し、作業ブランチ版で両ジョブ成功を確認済み。**PR #1 を main にマージして初めて cron に反映**
- [x] **Anonymous sign-ins 有効化**

### ⬜ 残タスク（漏らさない）
- [ ] **#2 URL Configuration**（Site URL / Redirect URLs）— アプリのディープリンク登録。Google設定とセット。**アプリのURLスキーム確定後（フェーズ2〜3）**
- [ ] **#3 Google OAuth プロバイダ設定**（Google Cloud Console で Client ID/Secret 発行 → Supabase登録）— **認証画面実装時**
- [ ] **Allow manual linking を ON**（Auth → Sign In/Providers）— **匿名→Google昇格（`linkIdentity`）実装時**。#3とセット
- [ ] **#4 Edge Function `generate-explanation` をデプロイ ＋ Secret `ANTHROPIC_API_KEY`（必要なら `CLAUDE_MODEL`）**— **AI解説実装時（フェーズ3）**。IF設計: [edge-function-claude.md](./design/edge-function-claude.md)
- [x] アプリが使うAPIキーの確定 → **publishable（`sb_publishable_...`）で確定**（2026-12-12）。匿名サインイン＋`items` の INSERT/SELECT/UPDATE/DELETE が通ることを REST で確認し、アプリ起動時の匿名サインインも成功（`auth.users` に匿名ユーザー作成）。未ログイン（anon ロール）での `items` 参照は 401 で拒否＝想定どおり。Legacy anon JWT は keepalive ワークフロー用にのみ残す
- [ ] （任意）`pg_uuidv7` 拡張を有効化（DB既定もv7に。未対応なら放置でOK＝クライアント生成で担保）

### 不要
- Storage（端末TTSのため）／ Realtime（オフライン同期方式のため）／ Email・Phone・SAML等の他プロバイダ

---

## フェーズ・ロードマップ

| フェーズ | 内容 | 状態 |
|---|---|---|
| 1. 基盤 | DBスキーマ・RLS・Supabase Auth(匿名)・keepalive | ✅ ほぼ完了（Google/Edgeは各実装段で） |
| 2. アプリ骨組み | Flutter初期化・テーマ(ColorScheme)・supabase接続・データ層 | ✅ ほぼ完了（データ層・同期・一覧/追加/詳細の基本まで） |
| 3. 機能実装 | 保存→一覧→詳細(AI解説/TTS)→復習→ブックマーク→設定/認証昇格 | 未 |
| 4. 仕上げ | テスト・CI・ベータ配信 | 未 |

---

## ブランチ運用の不整合・注意（branchリネーム起因 / 2026-06-04）

デフォルトブランチを `claude/rakuku-app-requirements-CawyG` → `main` にリネームし、
そのままだと環境のgitプロキシが `main` へのpushを **403** で拒否したため、
「**main維持＋作業ブランチ `claude/rakuku-app-requirements-CawyG` 運用**」に変更した。それに伴う事項：

### 要対応
- [x] **main へ作業ブランチを取り込む**：`claude/rakuku-app-requirements-CawyG`（最新）→ `main` を**常設PRでマージ**。これをしないと `main` が古いまま（現状 `project-status.md` 等が main 未反映）。
- [x] **常設PRの作成**（PR #1 としてマージ済み）
- [x] **ローカル移行後の運用を決定**：`main`・`develop` はリポジトリルールで PR 必須。作業は **短命の feature ブランチ → PR → main** で行う。`keepalive/heartbeat` は keepalive ワークフロー専用なので消さない
- [ ] **プレビューURLの基準を main に**：共有用の githack/htmlpreview リンクは将来 `main` 参照に統一（例 `.../komikonkon/Rakuku/main/prototype/index.html`）。リポジトリ内にハードコードは無いので、次に共有する時に差し替えればよい。

### 確認済み・問題なし
- ✅ **cron/keepalive**：ワークフローはブランチ名をハードコードしておらず、cronは**デフォルトブランチ（=main）**で実行。main に最終版ワークフロー（Legacy anon JWT・GRANT反映）が入っているため正常稼働。
- ✅ **ブランチ名のハードコード無し**：リポジトリ内（docs/workflows/prototype）に `claude/rakuku-app-requirements-CawyG` の直接参照は0件。
- ✅ **Secrets**（`SUPABASE_URL`/`SUPABASE_ANON_KEY`）はリポジトリ単位でブランチ非依存。

### 既知の別件（rename無関係）
- コミットの "Unverified" バッジ … 署名鍵がこの環境に無いだけ。履歴・コードに影響なし。必要なら後日対応。

---

## 技術選定（フェーズ2入口で確定する）

| 項目 | 採用 | 状態 |
|---|---|---|
| 状態管理 | **Riverpod** | ✅ 確定 |
| ローカルDB | **Drift（SQLite, offline-first）** | ✅ 確定 |
| ルーティング | **go_router** | ✅ 確定 |
| Flutter作成 | ローカルで `flutter create .`（platformは各自生成・gitignore） | ✅ 確定 |
| Material | **`material_ui`**（Flutter 3.47 で `flutter/material.dart` が非推奨になったため移行） | ✅ 確定 |

### フェーズ2 残タスク
- [x] 主要依存のメジャー更新（2026-12-12）：Riverpod 3.5 / go_router 18.2 / flutter_lints 6。drift を 2.36+（sqlite3 3.x が SQLite を同梱）に上げ、EOL の `sqlite3_flutter_libs` を削除
- [x] **削除の同期方式を決定 → 案A（墓石 `deleted_at`）**（2026-12-12）。設計: [sync.md](./design/sync.md)
- [x] **マイグレーション `20261212120000_soft_delete.sql` を Supabase に適用**（2026-12-15、MCP の apply_migration。items / collections に `deleted_at`、差分 pull 用インデックス4本）。※これ以前のマイグレーションは SQL Editor で適用したため、Supabase のマイグレーション履歴にはこの1件だけが載っている
- [x] データ層：Driftスキーマ（サーバと同型＋同期用列）＋列挙型＋DAO＋テスト（2026-12-12）
- [x] Supabase 同期 `SyncService`（push / pull・LWW・墓石・差分カーソル）＋ `ItemRepository`（2026-12-15）。匿名サインインは起動を待たせず同期処理の中で行う
- [ ] Repository の残り（Explanation：生成依頼 / Review：出題・結果保存 / Auth：Google 昇格）
- [x] 画面：ホーム一覧（ステータスバッジ・ブックマーク絞り込み・引っ張って同期・同期状態表示）、手動追加（S04）、詳細（ブックマーク・削除確認）
- [ ] 画面の残り：詳細の AI 解説・音声、音声入力（S05）、復習（S06〜S08）、設定（S09）
- [x] アプリが使うAPIキー確認 → publishable で確定
- [x] ローカルでビルド・起動（Flutter 3.50.3。`material_ui` 移行・ルートのネスト化・ja ロケール。手順と注意は `app/README.md`）
- [ ] （後で）プラットフォーム固有設定：STT/TTS権限・共有受け取り・ディープリンク（gitignore解除して個別コミット）
