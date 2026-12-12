# Rakuku 同期設計（offline-first / LWW / 墓石）

> 端末の Drift（SQLite）と Supabase（Postgres）の同期方式。
> 関連: [レイヤー構成](./architecture-layers.md) ／ [ER図](../er-diagram.md) ／ マイグレーション `supabase/migrations/20261212120000_soft_delete.sql`

- **最終更新**: 2026-12-12
- **状態**: スキーマ（端末・サーバ）確定。同期処理（`SyncService`）は次の PR で実装

---

## 1. 方針

| 項目 | 決定 |
|---|---|
| 正本 | 端末の Drift。画面は常にローカル DB を読む（オフラインでも動く） |
| ID | 端末で UUIDv7 を生成（サーバの既定値は保険） |
| 競合解決 | **LWW（後勝ち）**。比較は `updated_at` |
| 削除 | **墓石（論理削除）＝案A**。`deleted_at` を立てて通常の更新として同期する |
| 差分取得 | テーブルごとに「前回 pull した `updated_at` の最大値」をカーソルとして保持 |

### なぜ墓石か（案A を採用、2026-12-12）
物理削除すると、他の端末からは「行が無い」としか見えず、その端末に残っている同じ行が
次の push で復活してしまう。削除も「`deleted_at` が入った更新」として配れば、通常の
差分同期だけで全端末に伝わる。削除だけを即時送信する案B は、オフライン中の削除に弱いため不採用。

## 2. 対象テーブル

| テーブル | 端末で変更 | 墓石 | 備考 |
|---|---|---|---|
| items | 作成・ブックマーク・削除 | `deleted_at` | 削除は墓石 |
| collections | 作成・リネーム・削除 | `deleted_at` | MVP は未使用に近い |
| review_states | 復習結果の更新 | なし | items と 1対1。親の墓石に従う |
| explanations | なし（Edge Function が生成） | なし | pull のみ。親の墓石に従う |
| audios | なし | なし | MVP 未使用（同期対象外） |

## 3. 端末側の同期用カラム・テーブル

- 各同期テーブルに **`is_dirty`**（未 push の変更あり）を持つ。端末で変更したら `true`、push 成功で `false`。
- items / collections は **`deleted_at`** を持つ。一覧や復習の取得では `deleted_at IS NULL` のみを返す。
- **`sync_cursors`**（`table_name` → `last_pulled_at`）で差分取得の位置を保持。

## 4. 流れ（次の PR で実装）

1. **push**：`is_dirty = true` の行を upsert（items → review_states の順。FK のため親が先）。成功したら `is_dirty = false` とし、サーバが返した `updated_at` を反映。
2. **pull**：テーブルごとに `updated_at > カーソル` を取得し、ローカルへ反映。
   - ローカルが `is_dirty = true` で、かつローカルの `updated_at` の方が新しい行は上書きしない（LWW）。
   - 取得した行の `updated_at` の最大値をカーソルに保存。
3. 実行タイミング：起動時・保存直後・オンライン復帰時。

### 既知の割り切り
- サーバの `updated_at` はトリガで `now()` に上書きされるため、実質「サーバ到達順の後勝ち」。個人用アプリで同時編集が稀なので許容。
- 同一タイミングでコミットされたトランザクションの取りこぼしを避けるため、pull 時はカーソルから少し（数秒）戻して取得し、重複は upsert で吸収する。
- 墓石は当面削除しない（データ量が小さい）。将来消す場合は「最終同期が一定期間以上前の端末はフル再同期」とセットで行う。
