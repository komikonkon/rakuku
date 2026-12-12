-- 削除の同期（墓石方式 / 案A）
-- 設計根拠: docs/design/sync.md
--
-- オフライン同期では、ある端末で物理削除した行は他端末から見ると「単に無い」ため、
-- 他端末に残っている同じ行が次回 push で復活してしまう。
-- そこで削除は deleted_at を立てる論理削除（墓石）にし、updated_at の更新とともに
-- 通常の変更として pull で配る。
--
-- 対象は利用者が直接削除する items / collections のみ。
--   - explanations / review_states は items と運命を共にする（親 items の墓石で判断）。
--   - audios は不変・MVP未使用のため対象外。
-- 列の追加なので GRANT の追加は不要（テーブル単位の既存 GRANT がそのまま効く）。
-- RLS も変更不要（墓石も本人の行としてそのまま読める必要がある）。

alter table public.items       add column if not exists deleted_at timestamptz;
alter table public.collections add column if not exists deleted_at timestamptz;

-- 差分 pull（updated_at > 前回カーソル）用のインデックス。
-- review_states / explanations も同じく updated_at で差分を取る。
create index if not exists idx_items_user_updated         on public.items (user_id, updated_at);
create index if not exists idx_collections_user_updated   on public.collections (user_id, updated_at);
create index if not exists idx_review_states_user_updated on public.review_states (user_id, updated_at);
create index if not exists idx_explanations_updated       on public.explanations (updated_at);
