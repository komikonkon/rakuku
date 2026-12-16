# Rakuku レイヤー構成・主要クラス（詳細設計 lite）

> アプリ内部の層分けと主要クラスの責務を1枚にまとめた軽量設計。
> フルUMLクラス図は MVP では作らず、本書（責務＋関係）で代替する。
> 関連: [システム構成図](../architecture.md) ／ [ER図](../er-diagram.md) ／ [要件定義書](../requirements.md)

- **対象**: Rakuku MVP（Flutter + Supabase）
- **最終更新**: 2026-12-16

---

## 0. 技術選定（確定）

| 項目 | 採用 | 備考 |
|---|---|---|
| 状態管理 | **Riverpod**（3.x） | 画面状態・依存注入を一元化 |
| ローカルDB | **Drift（SQLite）** | offline-first。サーバと同型のテーブルを持ち同期 |
| ルーティング | **go_router** | 各画面はホームの子ルート（Android の戻る操作のため） |
| UI | **`material_ui`** | Flutter 3.47 で `flutter/material.dart` が非推奨になったための後継 |
| バックエンドSDK | `supabase_flutter` | Auth / PostgREST / Edge Functions |
| ID生成 | UUIDv7（`uuid` パッケージ） | クライアント生成（§ER） |
| 音声 | 端末TTS（`flutter_tts`）/ STT（`speech_to_text`） | `AudioClient` 抽象で将来クラウドTTSへ |

> 2026-12-12 に確定。バージョンは `app/pubspec.yaml` を参照。

---

## 1. レイヤー構成

```mermaid
%%{init: {'flowchart': {'curve': 'linear', 'nodeSpacing': 35, 'rankSpacing': 45}}}%%
flowchart TD
    subgraph UI["UI層（Widget + 画面状態）"]
        Screens["各画面 Widget<br/>(S01〜S10)"]:::app
        Controllers["画面コントローラ<br/>(Riverpod Notifier)"]:::app
    end
    subgraph Domain["ドメイン層（モデル・ロジック）"]
        Models["モデル<br/>Item / Explanation / Audio / ReviewState / Collection"]:::dom
        ReviewLogic["復習ロジック<br/>判定・出題順・タイプ強制"]:::dom
    end
    subgraph Data["データ層（Repository + データ源）"]
        Repos["Repository<br/>Item / Explanation / Review / Auth / Sync"]:::data
        Local["LocalDataSource<br/>(Drift / SQLite)"]:::data
        Remote["RemoteDataSource<br/>(Supabase SDK)"]:::data
    end
    subgraph Clients["抽象クライアント"]
        AiClient["AiClient<br/>(解説生成)"]:::cli
        AudioClient["AudioClient<br/>(TTS/STT)"]:::cli
        StorageClient["StorageClient<br/>(将来)"]:::cli
    end

    Screens --> Controllers --> Repos
    Controllers --> ReviewLogic
    Repos --> Models
    Repos --> Local
    Repos --> Remote
    Repos --> AiClient
    Controllers --> AudioClient
    Remote --> SB["Supabase<br/>Auth/PostgREST/Edge"]:::ext
    AiClient --> SB

    classDef app  fill:#E3F2FD,stroke:#1976D2,color:#0D47A1;
    classDef dom  fill:#EDE7F6,stroke:#5E35B1,color:#311B92;
    classDef data fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20;
    classDef cli  fill:#FFF3E0,stroke:#EF6C00,color:#E65100;
    classDef ext  fill:#ECEFF1,stroke:#546E7A,color:#263238;
```

**依存方向**：UI → ドメイン → データ → 外部。上位は下位のインターフェースにのみ依存する（逆流させない）。

---

## 2. 主要クラスと責務

### ドメインモデル（ER図と1対1）
| クラス | 対応テーブル | 主なフィールド | 備考 |
|---|---|---|---|
| `Item` | items | itemId, userId, collectionId?, sourceText, itemType, inputMethod, isBookmarked, genStatus, createdAt, updatedAt | 保存アイテム |
| `Explanation` | explanations | explanationId, itemId, meaning, coreImage, nuance, examples[], model | AI解説（0/1） |
| `Audio` | audios | audioId, itemId, target, storagePath? | クラウドTTS時のみ |
| `ReviewState` | review_states | reviewStateId, itemId, userId, status, lastReviewedAt?, lastUsedHint?, lastRevealed?, lastCorrect?, reviewCount | 学習状態（1対1） |
| `Collection` | collections | collectionId, userId, name | MVPは既定1件 |
| `Example`（値） | (explanations.examples 内) | en, ja | jsonb の要素 |

### Repository
| クラス | 責務 | 主メソッド（例） |
|---|---|---|
| `ItemRepository` | アイテムCRUD・一覧・絞り込み | `create(Item)`, `list({bookmarkedOnly})`, `get(id)`, `delete(id)`, `setBookmark(id,bool)` |
| `ExplanationRepository` | 解説の取得・生成依頼・保存 | `getByItem(itemId)`, `generate(itemId)`（AiClient経由） |
| `ReviewRepository` | 出題対象取得・結果保存 | `buildSession({count,bookmarkedOnly})`, `submitResult(ReviewResult)` |
| `AuthRepository` | 匿名開始・Google昇格・状態 | `ensureAnonymous()`, `signInWithGoogle()`, `currentUser` |
| `SyncService` | ローカル↔リモート同期（LWW・墓石。[同期設計](./sync.md)） | `sync()`（= サインイン確認 → `pushPending()` → `pullChanges()`） |
| `SyncController` | 同期の実行窓口。同時に1本だけ走らせ、状態（同期中・失敗など）を画面に出す | `sync()`（起動時・復帰時・保存直後・引っ張って更新で呼ぶ） |

### 抽象クライアント（差し替え可能）
| インターフェース | 実装（MVP） | 将来 |
|---|---|---|
| `AiClient` | Edge Function 経由で Claude 呼び出し | モデル差し替え |
| `AudioClient` | 端末TTS（`flutter_tts`）/ STT | クラウドTTS |
| `StorageClient` | （未使用） | Supabase Storage |

### UI・状態
| クラス | 責務 |
|---|---|
| 各画面 Widget（S01〜S10） | 描画のみ。状態はコントローラから受け取る |
| `ReviewSessionController` | 復習1セッションの状態機械を保持（[状態遷移図](./review-state-machine.md)） |
| `HomeController` / `ItemDetailController` 等 | 一覧・詳細の取得と操作 |

---

## 3. ディレクトリ構成（domain/review・data/clients・features/share は未作成）

```
lib/
  main.dart
  app/                 # テーマ(ColorScheme=確定トークン)・ルーティング・DI
  core/                # 共通(エラー・結果型・uuid・日時)
  domain/
    models/            # Item, Explanation, ReviewState, ...
    review/            # 判定・出題順・タイプ強制ロジック
  data/
    local/             # Drift(テーブル/DAO)
    remote/            # Supabase との送受信（SyncRemote）
    sync/              # SyncService / SyncController（同期）
    repositories/      # *Repository 実装
    clients/           # AiClient / AudioClient / StorageClient
  features/
    home/ detail/ add/ review/ settings/ share/   # 画面＋Controller
    common/            # 画面共通の部品（ステータスバッジ等）
supabase/
  migrations/          # DDL（本リポジトリ既存）
  functions/           # Edge Functions（生成）
```

---

*本書は要件定義書 v1.1／ER図に追従する。技術選定の確定・実装で差異が出たら更新する。*
