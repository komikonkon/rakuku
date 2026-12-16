# Rakuku セットアップ進捗・残タスク（Living Doc）

> プロジェクトの構築状況と「あとでやる」残タスクを追跡する。完了したらチェックを入れ、
> 新しい残タスクが出たらここに追記する。クラウドセッションは毎回リセットされるため、
> 進捗の正本はこのファイル（リポジトリ）に置く。
> 関連: [要件定義書](./requirements.md) ／ [詳細設計](./design/architecture-layers.md)

- **最終更新**: 2026-12-16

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

## 画面の実装ルールと、モックとの残差

**画面を作る・直すときは、先に確定モック `prototype/index.html` の該当画面と、要件定義書・画面一覧・画面遷移図・詳細設計を読む。** 見た目・文言・配置はモックに合わせる（要件定義書 §12 #10「確定モックは prototype/index.html」）。モックと違う形にするときは、理由をここに書く。

2026-12-16 時点で、作った画面とモックの差（＝これから埋めるもの）：

| 画面 | モックにあって未実装のもの | 実装する時期 |
|---|---|---|
| S01 起動 | ロゴ・キャッチコピーの起動画面 | プラットフォーム設定（ネイティブのスプラッシュ）と一緒に |
| S02 一覧 | 各行の「意味」は解説ができた行だけに出る（仕組みは実装済み） | AI 解説の実装で埋まる |
| S03 詳細 | 「🔊 発音を聞く」（端末 TTS）、「↻ 解説を作り直す」、生成中／生成エラー（D02） | AI 解説・TTS の実装時 |
| S04/S05 追加 | 「音声で追加」（認識候補から選択）、「保存後、解説と音声を自動生成します」の案内 | 音声入力・AI 解説の実装時 |
| S06〜S08 復習 | 出題数・出題対象チップ、優先順の説明、ステータス件数、セッション、結果（いまは仮画面） | 復習の実装時 |
| S09 設定 | ゲスト表示・Google ログイン・既定の出題数・ダークモード・アカウント削除（いまは仮画面） | 認証の実装時 |
| S10 共有 | 共有保存ミニ UI | 共有受け取りの実装時 |

モックに無いが入れているもの：一覧の右上の同期状態アイコン（画面一覧の D04「同期中 / オフライン表示」の要件のため）。

---

## 運用メモ（ハマりどころ）

> 2026-12-12 のクラウド → ローカル移行時の引き継ぎ書（handoff.md）から、今も有効な情報を移したもの。引き継ぎ自体は完了済み。

### Supabase
| 項目 | 値・注意 |
|---|---|
| project ref | `hmfznkvfburqwklhoqav`（`https://hmfznkvfburqwklhoqav.supabase.co`）／ ap-south-1 / Free / Postgres 17 |
| 新しいテーブル | **「Automatically expose new tables」が OFF**。テーブルを作ったら **`GRANT` を必ず付ける**（無いと PostgREST から 401。例: `supabase/migrations/20260604130000_grants.sql`）。列の追加だけなら不要 |
| API キー | アプリは publishable（`sb_publishable_...`）。**JWT ではない**ので `Authorization: Bearer` に入れると 401。keepalive ワークフローだけ Legacy anon JWT（Secret `SUPABASE_ANON_KEY`）を使う |
| ID | DB の既定値は v4 フォールバック（`pg_uuidv7` 無し）。**ID は端末（Dart）で UUIDv7 を生成**する |
| RLS | 全テーブル ON。explanations / audios は items 経由で本人判定 |
| マイグレーション履歴 | keepalive / initial_schema / grants の3本は SQL Editor で手動適用したため、Supabase の履歴には載っていない。soft_delete 以降は MCP の apply_migration で適用（履歴に載る） |

### GitHub
- リポジトリは **`komikonkon/rakuku`（小文字）**。旧名 `Rakuku` はリダイレクトされる
- リポジトリルール **`main&develop`**：`main` は PR 経由でのみ変更・削除/force-push 禁止。admin は例外扱い（bypass）でマージできる。`develop` ブランチは使っていない（ルールの対象に名前があるだけ）
- 作業は **短命の feature ブランチ → PR → main**。使い終わったブランチは削除する
- Secrets：`SUPABASE_URL` / `SUPABASE_ANON_KEY`（Legacy anon JWT。keepalive 用）
- 2026-06-04 にデフォルトブランチを `claude/rakuku-app-requirements-CawyG` → `main` にリネームし、クラウド期間中はその作業ブランチ＋常設 PR #1 で運用していた。PR #1 マージ後、作業ブランチは 2026-12-16 に削除済み
- クラウド環境で作ったコミットは GitHub 上で "Unverified"（署名鍵が無かっただけ。履歴・コードに影響なし）

### keepalive（`.github/workflows/supabase-keepalive.yml`）
- 毎日 06:00 UTC に Supabase へ ping（リトライ付き）。無料枠の一時停止対策
- 自分自身を再有効化し、最終 push から45日経っていたら **`keepalive/heartbeat`** ブランチにハートビートコミット（GitHub の「60日無活動」でワークフローが止まる対策。2026-08-06 に実際に止まった）。**このブランチは消さない**（消しても次回自動で作り直される）
- 手動実行の `force_heartbeat` 入力で、日数に関係なくハートビートを試せる
- 定番の `gautamkrishnar/keepalive-workflow` は GitHub に無効化されていたため使わず自前実装

### その他
- 共有用プレビュー（githack / htmlpreview）のリンクは、次に共有するときに `main` 参照へ差し替える（リポジトリ内にハードコードは無い）

---

## 技術選定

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
- [x] 確定モック（`prototype/index.html`）への準拠（2026-12-16）：下部タブ（一覧/復習/設定）、一覧の行（英語＋★／意味／種別→ステータス）、絞り込みチップ、Primary の ＋、詳細の見出し（種別・ステータス・★）とセクション、追加画面（✕・文言）
- [ ] 画面の残り：詳細の AI 解説・音声、音声入力（S05）、復習（S06〜S08）、設定（S09）
- [x] アプリが使うAPIキー確認 → publishable で確定
- [x] ローカルでビルド・起動（Flutter 3.50.3。`material_ui` 移行・ルートのネスト化・ja ロケール。手順と注意は `app/README.md`）
- [ ] （後で）プラットフォーム固有設定：STT/TTS権限・共有受け取り・ディープリンク（gitignore解除して個別コミット）
