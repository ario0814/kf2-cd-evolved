# UI コンセプト画像（実装用の参考）

既存 UI.md（CDEvolvedUI / CDTheme / EvolvedStyle / KFGUI）の指針に合わせたコンセプト。前回の回答、3ファミリー、およびLabsの7モード詳細ルールの図や画面イメージはPNGとして再構成（実画面のキャプチャではない）。画像の値は架空、UIをそのまま採用する義務はない。

| 項目 | 色 |
|---|---|
| Backdrop | #101318 |
| Surface | #191E26 |
| Sunken | #0A0C10 |
| Raised | #242B36 |
| Hover | #343E4E |
| Border | #424C5C |
| Accent | #F5A623 |
| Text | #E8EBEF |
| Muted | #96A0AD |
| Positive / Negative | #58C878 / #E65448 |

- 角丸・面取りなし、1px枠、余白を確保する。
- 琥珀色は選択中・フォーカス・重要操作。緑赤は状態に限る。Rogueliteのレアリティの青/紫等は明示的な意味を持つ追加案で、他のUI配色とは区別。色だけでカード属性を識別させない。選択は左端の琥珀線で表現。色だけで識別しない。
- 見出しと情報の重複を避け、英語が長い場合も表示が欠けないこと。翻訳は既存ローカライズ機構を使用。
- 画像はWeb風のデザイン資料で、UE3/KFGUIの実現可能な部品に置き換えて構わない。特にHUDは戦闘視界への占有を抑制。Web側の画面は既存ナビ/配色の整合を取る。

## 画像一覧
| PNG | 内容 / 実装先の候補 |
|---|---|
| 01_roguelite.png | 更新：Trader中の3択・レアリティ・能力例 |
| 02_director.png | 更新：4状態のテンション変化・繰り返し・時間 / 間隔倍率 |
| 03_team_hud.png | 6人の味方情報・警告 |
| 04_trader.png | Dosh不足/余剰、任意の資金移動・準備 |
| 05_wipe_scenario.png | 全滅分析→再生→近似シナリオ→比較の流れ |
| 06_personal_coach.png | 戦績に基づく改善提案 |
| 07_ghost_challenge.png | 現在と自己ベストのWave内比較 |
| 08_skill_certification.png | パーク技術の認定等級と試験候補 |
| 09_map_mastery.png | マップごとの進捗 |
| 10_fleet_manager.png | 複数インスタンスの管理ダッシュボード |
| 11_architecture.png | 共通Core・6モジュール・運用分離 |
| 12_mode_select.png | 3ファミリー選択（Classic/Labs/Training）・現在/次回設定 |
| 13_classic.png | Classicの4プロファイルと機能・記録区分 |
| 14_labs.png | Labsの7テンプレート・ルール／記録 |
| 15_custom_labs.png | Custom Labs組合せ設定・競合拒否の例 |
| 16_training.png | Trainingの7メニューと目的・資格 |
| 17_free_practice.png | Zed/装備/資源/終了条件の自由練習設定 |
| 18_learning_loop.png | Play→分析→Coach→Training→再挑戦の接続 |
| 19_records.png | 統合プロフィールにおけるランキング・練習記録の分離 |
| 20_matrix_overview.png | 主要機能の3ファミリー配分概要（全配分は06_MODE_SPEC） |
| 21_roguelite_balance.png | レアリティ抽選重み、成長の試算、効果上限 |
| 22_boss_rush.png | 6Stage構想、負荷内訳例、Trader経済 |
| 23_director_rules.png | 4状態の時間・スポーン間隔、余力指標重み、クールダウン |
| 24_chaos_event.png | イベント予告・効果・残り時間の画面 |
| 25_chaos_catalog.png | 10イベントの効果、時間、負荷ポイント予算 |
| 26_hardcore.png | HardcoreとExtreme Hardcoreの制約比較 |
| 27_casual.png | チーム共有救済リソースと条件 |
| 28_custom_compatibility.png | Custom Labs組合せ許可・未解放・禁止 |
| 29_balance_analytics.png | Labs共通の指標と選択率の架空ダッシュボード |

## 改訂2の画面要件
- 12はFamily選択、13〜16はテンプレート/メニュー選択、15/17は各設定画面。Family、Template、既存DifficultyMode、ランキング資格と適用待ちを独立表示。
- LabsのCustom画面は未検証の組合せ例を明確に拒否。TrainingのFree Practiceは認定の固定条件と別画面。
- 統合プロフィールにはClassic・Labs・Trainingのタブを設け、異条件の成績を単一順位にしない。

## 改訂3の画面要件
- Roguelite：カードの効果・レアリティ・実効上限・残時間・選択済みの表示。Legendaryや特殊効果は初期未解放と明示する。
- Boss Rush：ラウンド・ボス順・Trader・報酬・到達条件を表示。6Stage混成は将来構想で、単体固定順から始める。
- Director：負荷の概念値と実効スポーン間隔を区別し、詳細制御は管理/分析画面へ。
- Chaos：予告→発動/残り→解除を表示。視覚効果はアクセシビリティと実装制約に配慮。
- Hardcore/Casual：選択した制約・救済回数・記録資格を事前説明。Shared救済はチーム単位の残数で、HUDとサーバーの実効値を一致させる。
- Custom Labs：未検証組合せは説明付きで拒否。非Rankedであることだけを理由に禁止効果を解放しない。
- Balance Analytics：条件・ルール版・サンプル数・分母を併記、能力提示回数を選択率の分母に。画像は例の画面であり正式値や実測ではない。

全画像を一度に閲覧するには mockups/index.html を開く。ローカルのみで表示し、外部素材やネットワークは不要。画像のUIは静的モックで機能はしない。
