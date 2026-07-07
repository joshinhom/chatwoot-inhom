# 自研 AI 助理（Captain 對等版）第一期 — 設計文件

日期：2026-07-06
狀態：已核准，待撰寫實作計畫
取代：[2026-07-01-ai-concierge-mvp-design.md](2026-07-01-ai-concierge-mvp-design.md)（該 MVP 範圍已併入本設計的第一期，不再單獨實作）

## 背景

Chatwoot 的 AI 客服功能「Captain」後端邏輯全部位於 `enterprise/` 目錄，受付費商業授權
約束，不可在生產環境免費使用。依既有架構決策（見 memory：
project-chatwoot-customization-architecture），我們不授權、不抄用 enterprise 程式碼，
改為自研一套功能與體驗幾乎一致的 AI 助理。

關鍵事實（2026-07-06 逐一驗證）：

- Captain 的**前端**（頁面、元件、API client）位於 `app/javascript/`，屬 MIT 授權核心，
  可合法沿用與修改。
- 後端所需套件 `pgvector`、`neighbor`、`ruby-openai`、`ruby_llm`、`ruby_llm-schema`
  已存在於核心 `Gemfile`（MIT 範圍），無須新增依賴。
- 前端透過 `FEATURE_FLAGS.CAPTAIN` 與 `installationTypes: [CLOUD, ENTERPRISE]` 雙重
  閘門顯示功能，自架社群版會看到付費牆（`Paywall.vue` / `PageLayout.vue`）。

## 目標（第一期範圍）

1. **助理管理**：建立/編輯助理（名稱、描述、角色個性、產品名、歡迎語、轉真人訊息、
   防護欄 guardrails、指導原則 guidelines），連結收件匣。
2. **文件知識庫（RAG）**：貼網址 → 抓取內容 → LLM 拆解為 FAQ 問答對 → 向量化 →
   供檢索。
3. **自動回覆 + 轉真人**：客戶提問由 AI 依知識庫作答；答不出或客戶要求真人時轉交
   人工，附 AI 摘要私人備註。
4. **FAQ 自動學習 + 審核**：從已解決對話萃取問答對，待人工核准後才進入知識庫。
5. **Playground**：後台模擬對話測試助理回答品質，不建立真實對話。

## 非目標（列為第二期，本期前端入口先隱藏）

- Copilot（客服側邊欄 AI 助手）。
- Scenarios（情境式子代理路由）與自訂 HTTP 工具（function calling）。
- 用量計費 / 額度限制模組（Chatwoot 雲端商業邏輯，自家產品不需要）。
- Firecrawl 整站爬取（本期僅內建單頁抓取；Firecrawl 列為未來選配，避免新增付費
  外部依賴）。

## 授權防線（不可妥協的約束）

- 後端程式碼全部放在新的 `custom/` 目錄。**允許閱讀、參考 `enterprise/` 的架構與
  行為**（授權允許 dev/test 閱讀），但**不得逐字複製，也不得只做表面改名（改類別
  名、換變數、把提示詞換句話說）就搬用**——著作權看的是實質相似度而非表面像不像。
  正確作法：讀懂後蓋起來，用自己的理解獨立重寫；提示詞骨架、流程結構、資料模型
  細節都應是自己重新設計的產物，而非對照 enterprise 逐段轉寫。
- 生產部署維持既有決策：建置產物剝離 `enterprise/`。
- HTTP 路徑沿用 `/api/v1/accounts/:id/captain/...` —— 這是 MIT 前端 API client 的
  呼叫合約，屬前端程式碼的一部分，非 enterprise 程式碼；沿用它是前端相容的必要
  條件，不構成授權疑慮。
- 自家後端的類別、資料表、i18n key 一律使用自家命名（`Custom::Concierge::*`、
  `custom_concierge_*` 前綴），與 enterprise 命名空間無任何重疊。

## 架構

### 擴充點（全部不改核心檔案）

- `ChatwootApp.extensions`（`lib/chatwoot_app.rb`）在 `custom/` 目錄存在時自動納入
  `"custom"` 命名空間；`prepend_mod_with` / `include_mod_with` 機制
  （`config/initializers/01_inject_enterprise_edition_module.rb`）原生支援解析
  `Custom::` 模組。
- **一次性前置**：`config/application.rb` 目前只把 `enterprise/` 接進
  eager_load_paths，需比照補上 `custom/`（`custom/app/**`、`custom/lib`、
  `custom/listeners`、`custom/app/views`、`custom/config/initializers`、routes）。
- **路由順序**：自家路由必須在 enterprise 路由之前載入，確保開發環境（enterprise/
  仍在磁碟上）的 `/captain/*` 請求也由自家 controller 處理；生產環境 enterprise 被
  剝離，不存在競爭。
- **訊息觸發點**：`MessageTemplates::HookExecutionService`（`app/models/message.rb`
  中每則新訊息觸發）以 `prepend_mod_with` 掛上
  `Custom::MessageTemplates::HookExecutionService`。
- **轉真人**：沿用核心 `Conversation#bot_handoff!`（非 Captain 專屬），不自建狀態機。
- **收件匣關聯**：透過核心已存在的 `Inbox.include_mod_with('Concerns::Inbox')` 掛上
  `Custom::Concerns::Inbox`。

### API 合約相容

自研 controllers 提供與前端 `app/javascript/dashboard/api/captain/*` 期待完全一致的
路徑與 JSON 格式（欄位名、分頁、狀態值）。實作時以前端 API client 與 store 的實際
讀取欄位為契約來源，並以 request spec 鎖定格式。第一期需覆蓋：assistants、
inboxes（助理↔收件匣）、documents、responses（含 pending/審核）、playground 訊息
端點。copilot、scenarios、customTools、tasks、messageReports 等端點本期不實作，
對應前端入口隱藏。

### 前端修改清單（僅此三類，控制上游同步衝突面）

1. 解除付費牆：`captain.routes.js` 的 `installationTypes` 閘門與
   `Paywall.vue`/`PageLayout.vue` 的顯示判斷，讓自架版在功能旗標開啟時可用。
2. 品牌文案：介面上的 "Captain" 字樣經 i18n（`en.json` 等）改為中性產品名
   （預設「AI 助理」，純文案隨時可改）。
3. 隱藏第二期入口：Copilot、Scenarios、自訂工具、Tasks 相關選單/分頁本期不顯示。

## 資料模型（5 張新表）

```
custom_concierge_assistants
  account_id      bigint, not null, index
  name            string, not null
  description     text
  config          jsonb, default {}   # persona、product_name、歡迎語、轉真人訊息、
                                      # 功能開關、guardrails、guidelines
  timestamps

custom_concierge_assistant_inboxes    # 一個助理多個收件匣；一個收件匣僅一個助理
  assistant_id    bigint, not null
  inbox_id        bigint, not null, unique index
  timestamps

custom_concierge_documents
  account_id      bigint, not null
  assistant_id    bigint, not null, index
  external_link   string, not null    # 同一助理內唯一
  name            string
  content         text                # 抓取並清洗後的原文
  status          integer             # in_progress / available / failed
  timestamps

custom_concierge_responses            # 知識庫的最小單位（FAQ 問答對）
  account_id      bigint, not null
  assistant_id    bigint, not null, index
  question        text, not null
  answer          text, not null
  embedding       vector(1536)        # OpenAI text-embedding，neighbor 檢索
  status          integer             # pending / approved
  documentable    polymorphic         # 來源：document 或 conversation，可為空（手動建立）
  timestamps

custom_concierge_conversation_sessions  # AI 服務中標記與結果統計
  account_id      bigint, not null
  assistant_id    bigint, not null
  conversation_id bigint, not null, unique index
  status          integer             # active / resolved / handed_off / failed
  timestamps
```

RAG 行為與原服務一致：知識以「FAQ 問答對」為檢索單位（以問題找相似問題），文件
攝取與對話學習共用 `responses` 這一套儲存 / embedding / 檢索機制。

## 資料流

### 自動回覆

1. 客戶訊息進入已連結助理的收件匣，對話為 `pending`。
2. 掛鉤檢查：收件匣連結了助理、對話 `pending`、訊息為 `incoming` → 佇列背景工作
   （絕不在訊息建立路徑同步呼叫 LLM）。
3. 背景工作：客戶問題 embedding → pgvector 檢索 top-N 已核准 FAQ → 組合
   〔系統提示（人設 + guardrails + guidelines）＋檢索到的知識＋對話歷史（排除私人
   備註）〕→ 呼叫 OpenAI，要求結構化 JSON：
   `{ reply, reasoning, handoff: boolean, handoff_summary }`。
4. 回覆客戶。`handoff: true` 時：建立含摘要的私人備註 → `bot_handoff!` → 標記
   session 為 handed_off。
5. 轉真人後對話非 `pending`，步驟 2 的守門條件自然阻止 AI 再介入。

### 文件攝取

新增/更新文件 → 背景工作：單頁 HTTP 抓取 → HTML 清洗為純文字 → LLM 產生 FAQ
問答對（來源為官方文件，直接 `approved`）→ 逐筆 embedding → `status: available`。
抓取或解析失敗 → `status: failed`，前端顯示狀態。

### FAQ 學習

對話標記「已解決」→ 背景工作：LLM 從對話萃取具沉澱價值的問答對 → 以 `pending`
入庫（不做 embedding）→ 管理者在後台核准/拒絕 → 核准時才 embedding 並進入檢索
範圍。未經核准的內容永不影響 AI 回答。

### Playground

無狀態端點：收測試訊息 → 跑與正式流程相同的檢索 + 生成 → 直接回傳，不建立
conversation / message 任何實體。

## 提示詞設計原則

- 全部自行撰寫，不參考 enterprise 提示詞。
- 跨產業中性：不得出現房地產等特定垂直詞彙；人設、產品資訊全部來自助理 `config`。
- 結構化輸出一律走 `ruby_llm-schema` 定義 JSON schema。

## 錯誤處理

- LLM 逾時 / API 錯誤 / 回傳缺欄位：記 log、不回覆內容，直接轉真人並送通用「為您
  轉接專人」訊息（i18n），session 標記 `failed`。
- embedding 失敗（文件攝取）：該文件標 `failed`，不影響既有知識。
- OpenAI 金鑰未設定：後台操作時明確報錯（fail loudly），不靜默跳過。

## 設定

- OpenAI API key：環境變數（沿用 `lib/llm` 既有的 RubyLLM 設定機制）。
- 帳號功能旗標 `captain_integration`：由 Super Admin / console 開啟。

## 測試計畫

- 模型 spec：驗證、關聯、unique index 行為。
- 背景工作 spec：LLM 呼叫一律 stub；覆蓋回覆/轉真人/失敗三路徑、文件攝取成功與
  失敗、FAQ 學習之 pending 流程。
- Request spec（API 契約）：每個端點的回傳格式對齊前端 API client 期待欄位。
- 掛鉤 spec：僅在「有助理 + pending + incoming」時佇列工作；其餘情境不觸發。
- 手動驗收（本機 docker）：設定助理 → 掛文件 → 網頁小工具問答 → 轉真人 →
  已解決對話產生 pending FAQ → 審核通過後影響後續回答。

## 分期路線圖

- **第一期（本設計）**：助理管理、文件 RAG、自動回覆/轉真人、FAQ 學習 + 審核、
  Playground。
- **第二期（另立設計文件）**：Copilot 側邊欄、Scenarios + 自訂 HTTP 工具。
- **未定期**：Firecrawl 整站爬取選配、回答品質報表（messageReports）、
  captain_tasks 對等功能。
