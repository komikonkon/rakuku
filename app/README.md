# Rakuku アプリ（Flutter）

要件・設計は [`../docs`](../docs) を参照。技術スタック：**Flutter / Riverpod / go_router / Drift（SQLite, offline-first）/ supabase_flutter**。

## 初回セットアップ

このリポジトリには **Dart ソース（`lib/`）と `pubspec.yaml` のみ**を置いています。
プラットフォーム生成物（`android/`・`ios/` 等）は gitignore しており、各自で生成します。

```bash
cd app

# 1) プラットフォームフォルダを生成（既存の lib/ と pubspec.yaml はそのまま使われる）
flutter create . --org com.rakuku --project-name rakuku --platforms=android,ios

# 2) 依存解決＋コード生成（Drift の *.g.dart は gitignore 済みなので各自生成）
flutter pub get
dart run build_runner build
# 解決に失敗したら:
# flutter pub upgrade --major-versions

# 3) 接続情報を設定
cp env.example.json env.json    # SUPABASE_ANON_KEY に publishable キー（sb_publishable_...）を記入

# 4) 静的解析・テスト
flutter analyze
flutter test

# 5) 実行
flutter run --dart-define-from-file=env.json
```

> 接続情報なしでも `flutter run`（dart-define なし）で起動でき、UIだけ確認できます（ホームに未設定バナーを表示）。

### 確認済みの環境（2026-12-12）

- Flutter 3.50.3 / Dart 3.14.3（Windows 11）
- Android SDK＋**NDK 28.2.13676358**（Gradle が要求。sdkmanager で導入）
- Windows の「開発者モード」ON（プラグインのシンボリックリンクに必要）
- iOS は Mac が必要なので未確認

### Android エミュレーターで動かすとき

- Rakuku 用 AVD は `Rakuku`（Pixel 7 / API 35）。**ポートは 5554 以外を指定**（5554 は別アプリ用の常駐エミュレーターが前提で使用）
- エミュレーターでは **Impeller で一部の文字が描画されない**（例: 太字の「を」「始」が抜ける）ため、`--no-enable-impeller` を付ける。実機では不要

```bash
emulator -avd Rakuku -port 5560 -no-snapshot-save
flutter run -d emulator-5560 --dart-define-from-file=env.json --no-enable-impeller
adb -s emulator-5560 emu kill   # 使い終わったら停止（メモリ節約）
```

## ディレクトリ構成

```
lib/
  main.dart            # 起動・Supabase初期化
  app/                 # テーマ(ColorScheme)・ルーティング・アプリ本体
  core/                # 環境変数など共通
  domain/models/       # 列挙型（サーバと同じ文字列）・値クラス
  data/local/          # Drift：テーブル・DB・DAO（同期設計は docs/design/sync.md）
  data/remote/         # Supabase との送受信（SyncRemote）
  data/sync/           # 同期（SyncService：push/pull・LWW、SyncController：実行窓口）
  data/repositories/   # Repository（ItemRepository）
  features/            # 画面（home/detail/add/review/settings）
```

## 現在の実装状況

- [x] プロジェクト雛形（pubspec / lint）
- [x] テーマ（確定トークン Indigo×ライト → `ColorScheme`）
- [x] ルーティング（go_router、S02〜S09の骨組み）
- [x] Supabase 初期化（匿名サインインは同期処理の中で行う）
- [x] ローカル DB（Drift のテーブル・DAO・テスト）
- [x] Supabase 同期（起動時・アプリ復帰時・保存直後・引っ張って更新）
- [x] 下部タブ（一覧／復習／設定）・ホーム一覧・手動追加・詳細（ブックマーク／削除）。見た目は確定モック `../prototype/index.html` に準拠
- [ ] 詳細の AI 解説・音声、音声入力、復習、設定

詳細な残タスクは [`../docs/project-status.md`](../docs/project-status.md)。
