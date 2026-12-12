# 引き継ぎ書：クラウドセッション → ローカルセッション

- **作成日**: 2026-12-12
- **引き継ぎ元**: Claude Code（クラウド実行。ローカルPCのコマンドは実行不可だった）
- **引き継ぎ先**: Claude Code（ユーザーのWindows PC上のローカルセッション）
- **進捗の正本**: [`docs/project-status.md`](./project-status.md)（残タスクはここを更新していく）

---

## 1. プロジェクト概要（30秒版）

**Rakuku**：日常で出会った英単語・フレーズを「アプリを開かず」保存し、Claude が日本語で
意味・コアイメージ・ニュアンス・例文を生成、タイピング想起で復習して定着させるアプリ。

- ペルソナ：日本語ネイティブの英語中級者（CEFR B1〜C1）
- 構成：**Flutter（iOS/Android）＋ Supabase（Auth/Postgres/Edge Functions）＋ Claude API**
- 技術選定（確定）：**Riverpod / go_router / Drift（offline-first）/ supabase_flutter**
- UI：**Indigo × ライト**（トークンは `docs/requirements.md` §12 #10、`app/lib/app/theme.dart`）

### ドキュメント地図
| 何を知りたい | 見るファイル |
|---|---|
| 要件（機能・非機能・確定事項） | `docs/requirements.md` |
| システム構成・責務分担 | `docs/architecture.md` |
| DB（ER・規約・RLS・GRANT） | `docs/er-diagram.md` / `supabase/migrations/` |
| 画面 | `docs/screen-list.md` / `docs/screen-flow.md` / `prototype/index.html` |
| 詳細設計 lite | `docs/design/`（レイヤー構成・復習の状態遷移・Edge Function IF） |
| 進捗・残タスク | `docs/project-status.md` |

---

## 2. 現在地

| フェーズ | 状態 |
|---|---|
| 1. 基盤（DB・RLS・匿名認証・keepalive） | ✅ ほぼ完了（Google認証/Edge Functionは各実装段で） |
| 2. アプリ骨組み・データ層 | ▶ **バッチ1完了**（雛形・テーマ・ルーティング・Supabase接続）。**2026-12-12 ローカルでビルド・起動確認済み**（最新は project-status.md）。次はデータ層 |
| 3. 機能実装 | 未 |
| 4. 仕上げ | 未 |

---

## 3. ローカルセッションで最初にやること（順番どおり）

1. **PR #1 をマージ**（`claude/rakuku-app-requirements-CawyG` → `main`）
   - これをしないと `main` に最新（`app/`・`project-status.md`・keepalive恒久対策）が入らない。
   - **keepalive の恒久対策は main に入って初めて有効**（cron は default branch で動くため）。
2. **keepalive の動作確認**
   - Actions → Supabase Keepalive → Run workflow（main）。`ping` と `keep-workflow-alive` の両ジョブが成功すること。
   - 2026-12-12 に作業ブランチ版で手動実行し **両ジョブ成功を確認済み**（ping 200/200、自己再有効化、専用ブランチ `keepalive/heartbeat` へのハートビートコミット）。マージ後は main 上でもう一度確認すれば十分。
   - 同日朝の手動実行は HTTP 526 で失敗したが一時的なもので、リトライ追加後は成功。
3. **Flutter をローカルで動かす**（`app/README.md` 参照）
   ```bash
   cd app
   flutter --version                      # SDK が無ければインストール
   flutter create . --org com.rakuku --project-name rakuku --platforms=android,ios
   flutter pub get                        # 失敗時: flutter pub upgrade --major-versions
   copy env.example.json env.json         # anon/publishable キーを記入（gitignore 済み）
   flutter analyze
   flutter run --dart-define-from-file=env.json
   ```
   - pubspec のバージョンはクラウド環境で解決確認できていない（Flutter 未インストールだったため）。**最初のビルドエラーは想定内**なので直す。
   - 確認ポイント：Indigoテーマのホームが出る／画面遷移できる／匿名サインインが通る。
4. **アプリ用APIキーの確定**：`env.json` に publishable（`sb_publishable_...`）を入れて匿名サインイン＋DB読み書きが通るか。ダメなら Legacy anon JWT。結果を `project-status.md` に記録。
5. その後 **データ層**（Drift スキーマ＝サーバと同型、モデル、DAO、Repository、同期 LWW）へ。

---

## 4. Git / ブランチ運用

- default branch は **`main`**（元は `claude/rakuku-app-requirements-CawyG` をリネーム）。
- クラウド環境は git プロキシの制約で `main` へ直接 push できず、**作業ブランチ `claude/rakuku-app-requirements-CawyG` ＋ 常設 PR #1** で運用していた。
- **ローカルではこの制約は無い**。PR #1 マージ後は、`main` 直 or 短命の feature ブランチ＋PR、好きな運用に切り替えてよい（決めたら `project-status.md` に記録し、作業ブランチは削除可）。
- コミット署名：クラウド環境のコミットは GitHub 上 **Unverified**（環境の署名鍵が GitHub 未登録のため）。コード・履歴への影響なし。気になれば Squash merge で解消。

---

## 5. Supabase

| 項目 | 値・状態 |
|---|---|
| project ref | `hmfznkvfburqwklhoqav`（URL: `https://hmfznkvfburqwklhoqav.supabase.co`） |
| リージョン / プラン | ap-south-1 / Free |
| Postgres | 17 |
| 状態（2026-12-12） | ACTIVE_HEALTHY |
| 認証 | 匿名サインイン ON。Google は未設定 |
| マイグレーション | `supabase/migrations/` の3本（keepalive / initial_schema / grants）を **SQL Editor で手動適用済み** |

### 必ず知っておくこと（ハマりどころ）
- **「Automatically expose new tables」は OFF で作成**。→ **新しいテーブルを作ったら `GRANT` を明示**しないと PostgREST から 401 になる（`20260604130000_grants.sql` 参照）。
- **新方式 Publishable キーは JWT ではない**。`Authorization: Bearer` に入れると 401。keepalive ワークフローは **Legacy anon JWT** を Secret に使用中。
- UUID：DB 既定は v4 フォールバック（`pg_uuidv7` 無し）。**ID はクライアント（Dart）で UUIDv7 生成**する設計。
- RLS は全テーブル ON。explanations/audios は items 経由で認可。
- **Supabase MCP** をデスクトップ Claude に設定済み（`--read-only --project-ref=hmfznkvfburqwklhoqav`）。ローカルセッションで使えるならスキーマ確認に使う。スキーマ変更はマイグレーションファイル＋適用で。

### Supabase 残タスク（`project-status.md` と同じ）
- Google OAuth（Client ID/Secret）＋ URL Configuration（ディープリンク）＋ Allow manual linking ON — 認証画面実装時
- Edge Function `generate-explanation` デプロイ＋ `ANTHROPIC_API_KEY` — AI 解説実装時
- アプリの API キー確定 — 上記 3-4

---

## 6. GitHub

- リポジトリ名が **`komikonkon/rakuku`（小文字）** に変わっている（旧 `Rakuku` は GitHub がリダイレクト）。ローカルで clone する際は新しい名前で。
- リポジトリルール **`main&develop`**：main と develop は **PR 経由でしか変更不可**・削除/force-push 禁止（admin はバイパス可）。develop ブランチ運用を想定しているなら、方針を `project-status.md` に記録すること。
- Secrets：`SUPABASE_URL` / `SUPABASE_ANON_KEY`（Legacy anon JWT）
- ワークフロー：`.github/workflows/supabase-keepalive.yml`
  - 毎日 06:00 UTC に Supabase へ ping（リトライ付き）
  - 自分自身を再有効化 ＋ リポジトリの最終pushから45日経っていたら、専用ブランチ **`keepalive/heartbeat`** にハートビートコミット（**60日無活動による自動停止の対策**。2026-08-06 に実際に停止していた）。このブランチは消さないこと（消しても次回自動で再作成される）
  - 手動実行の `force_heartbeat` 入力で、日数に関係なくハートビートを試せる
  - ※ 定番の `gautamkrishnar/keepalive-workflow` は GitHub により無効化されていたため使わず自前実装

---

## 7. 引き継ぎ時点の未確定・要判断

- ブランチ運用（PR #1 マージ後の方針）
- アプリの API キー（publishable / legacy）
- Flutter の各パッケージバージョン（ローカルで解決）
- プラットフォーム固有設定（STT/TTS 権限、共有受け取り、ディープリンク）は platform フォルダ生成後に個別コミット（`app/.gitignore` で platform フォルダを除外中なので、必要なファイルは除外を解除して管理）
