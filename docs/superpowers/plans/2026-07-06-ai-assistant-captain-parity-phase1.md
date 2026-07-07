# 自研 AI 助理（Captain 對等版）第一期 實作計畫

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在 `custom/` 目錄自研一套 AI 助理後端，沿用 MIT 授權的 Captain 前端，達成助理管理、文件 RAG、自動回覆/轉真人、FAQ 學習審核、Playground 的完整體驗。

**Architecture:** 後端全部落在 `custom/` 命名空間，透過 Chatwoot 既有的 `prepend_mod_with`/`include_mod_with` 擴充機制掛入核心，不改核心檔案。Controllers 提供與前端 `app/javascript/dashboard/api/captain/*` 完全一致的 `/api/v1/accounts/:id/captain/...` 路徑與 JSON。LLM 走核心既有的 `Llm::Config`（RubyLLM + OpenAI），向量檢索用 `pgvector` + `neighbor`。

**Tech Stack:** Rails 7 / Ruby、PostgreSQL + pgvector、`neighbor` gem、`ruby_llm` + `ruby_llm-schema`、OpenAI（chat + embedding）、Sidekiq/ActiveJob、RSpec、Vue 3（前端沿用）。

## Global Constraints

- **授權防線**：可閱讀、參考 `enterprise/` 的架構與行為，但不得逐字複製、也不得只做表面改名就搬用（著作權看實質相似度）。讀懂後獨立重寫。API JSON 欄位契約仍以 MIT 前端（`app/javascript/` 的 api client / store / 元件）實際讀取為準——這是相容性的權威來源，比 enterprise jbuilder 更可靠。
- **命名**：後端類別在 `Custom::Concierge::*`；資料表前綴 `custom_concierge_`；不得出現 `Captain`/`Property`/`Building` 等字樣或垂直產業詞彙。
- **URL 路徑**：沿用 `/api/v1/accounts/:id/captain/...`（前端 API client 硬編的合約，屬前端範圍）。
- **提示詞**：全部自行撰寫，跨產業中性，人設/產品資訊全來自助理 `config`。
- **LLM 呼叫**：一律在背景工作內執行，絕不在訊息建立/請求路徑同步呼叫；測試一律 stub LLM。
- **失敗響亮**：OpenAI 金鑰未設定等設定錯誤要明確報錯，不靜默跳過。
- **Ruby 環境**：跑任何 `bundle`/`rspec` 前先 `eval "$(rbenv init -)"`，並一律用 `bundle exec`。
- **既有依賴**：`pgvector`、`neighbor`、`ruby_llm`、`ruby_llm-schema`、`ruby-openai` 已在核心 Gemfile，勿重複新增。

---

## File Structure

**前置接線**
- Modify: `config/application.rb` — 把 `custom/` 接進 eager_load_paths / views / initializers / routes
- Create: `custom/config/routes.rb` — 自家路由，先於 enterprise 載入

**資料層（models + migrations）**
- Create: `custom/app/models/custom/concierge/assistant.rb`
- Create: `custom/app/models/custom/concierge/assistant_inbox.rb`
- Create: `custom/app/models/custom/concierge/document.rb`
- Create: `custom/app/models/custom/concierge/response.rb`
- Create: `custom/app/models/custom/concierge/conversation_session.rb`
- Create: `custom/app/models/custom/concerns/inbox.rb`（給核心 Inbox 加關聯）
- Create: `db/migrate/*` × 5（表結構；migration 屬核心 schema，放核心 db/migrate）

**服務 / 工作**
- Create: `custom/lib/custom/concierge/llm_client.rb` — 封裝 chat + embedding
- Create: `custom/app/services/custom/concierge/retrieval_service.rb` — 向量檢索
- Create: `custom/app/services/custom/concierge/response_builder_service.rb` — 組 prompt + 生成
- Create: `custom/app/services/custom/message_templates/hook_execution_service.rb` — 掛鉤觸發
- Create: `custom/app/jobs/custom/concierge/response_job.rb` — 自動回覆
- Create: `custom/app/jobs/custom/concierge/document_ingestion_job.rb` — 文件攝取
- Create: `custom/app/jobs/custom/concierge/faq_learning_job.rb` — FAQ 學習
- Create: `custom/app/listeners/custom/concierge_listener.rb` — 監聽對話已解決

**API（controllers + jbuilder，路徑對齊前端）**
- Create: `custom/app/controllers/custom/api/v1/accounts/captain/base_controller.rb`
- Create: `.../captain/assistants_controller.rb`
- Create: `.../captain/inboxes_controller.rb`
- Create: `.../captain/documents_controller.rb`
- Create: `.../captain/assistant_responses_controller.rb`
- Create: `custom/app/views/api/v1/accounts/captain/**/*.json.jbuilder`

**前端（三類最小修改）**
- Modify: `app/javascript/dashboard/routes/dashboard/captain/captain.routes.js`（解閘門、隱藏第二期）
- Modify: `app/javascript/dashboard/components-next/captain/pageComponents/Paywall.vue` 或 `PageLayout.vue`
- Modify: `config/locales/en.json`（品牌文案）

---

## Task 0: 接線 custom/ 目錄

**Files:**
- Modify: `config/application.rb:42-53`
- Create: `custom/config/routes.rb`
- Create: `custom/app/models/custom/.keep`
- Test: `spec/lib/chatwoot_app_spec.rb`（沿用既有；驗證 `custom?` / `extensions`）

**Interfaces:**
- Produces: `ChatwootApp.custom? == true`（因 `custom/` 目錄存在）；Rails 會 eager load `custom/app/**`；自家路由在 enterprise 前掛載。

- [ ] **Step 1: 建立目錄佔位檔，讓 `custom/` 存在於磁碟**

```bash
mkdir -p custom/app/models/custom custom/config
touch custom/app/models/custom/.keep
```

- [ ] **Step 2: 寫失敗測試 — 確認 custom 已被辨識**

```ruby
# spec/lib/chatwoot_app_spec.rb 追加
describe '.extensions with custom dir' do
  it 'includes custom when custom dir exists' do
    expect(ChatwootApp.custom?).to be(true)
    expect(ChatwootApp.extensions).to include('custom')
  end
end
```

- [ ] **Step 3: 執行測試確認結果**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/lib/chatwoot_app_spec.rb -e "includes custom"`
Expected: PASS（`custom?` 已由核心支援，只是先前無目錄）。若 FAIL 表示目錄未建立。

- [ ] **Step 4: 接 application.rb**

在 `config/application.rb` 既有 enterprise 區塊（第 42-53 行）之後，加入 custom 對應行：

```ruby
if ChatwootApp.custom?
  config.eager_load_paths << Rails.root.join('custom/lib')
  config.eager_load_paths << Rails.root.join('custom/listeners')
  # rubocop:disable Rails/FilePath
  config.eager_load_paths += Dir["#{Rails.root}/custom/app/**"]
  # rubocop:enable Rails/FilePath
  config.paths['app/views'].unshift('custom/app/views')

  custom_initializers = Rails.root.join('custom/config/initializers')
  Dir[custom_initializers.join('**/*.rb')].each { |f| require f } if custom_initializers.exist?
end
```

- [ ] **Step 5: 掛載自家路由（先於 enterprise）**

先確認核心 `config/routes.rb` 如何載入 enterprise 路由：

Run: `grep -n "enterprise/config/routes\|custom/config/routes\|draw" config/routes.rb`

在核心 `config/routes.rb` 中，於載入 enterprise 路由那行**之前**，加入：

```ruby
Dir[Rails.root.join('custom/config/routes.rb')].each { |route_file| instance_eval(File.read(route_file)) } if ChatwootApp.custom?
```

（若核心採 `draw(:enterprise)` 形式，改為在對應位置以相同慣例載入 `custom`；以核心實際寫法為準。）

先放一個空的 `custom/config/routes.rb`：

```ruby
Rails.application.routes.draw do
  # 後續 Task 逐步填入 captain 相容路由
end
```

- [ ] **Step 6: 啟動確認無誤**

Run: `eval "$(rbenv init -)" && bundle exec rails runner "puts ChatwootApp.extensions.inspect"`
Expected: 輸出包含 `"custom"`，且無載入錯誤。

- [ ] **Step 7: Commit**

```bash
git add config/application.rb config/routes.rb custom/
git commit -m "chore(custom): wire up custom/ extension namespace"
```

---

## Task 1: Assistant 模型與資料表

**Files:**
- Create: `db/migrate/<ts>_create_custom_concierge_assistants.rb`
- Create: `custom/app/models/custom/concierge/assistant.rb`
- Create: `spec/custom/models/custom/concierge/assistant_spec.rb`
- Create: `spec/factories/custom_concierge_assistants.rb`

**Interfaces:**
- Produces: `Custom::Concierge::Assistant`，屬性 `account_id, name, description, config(jsonb)`；`config` 內含 `instructions, product_name, handoff_message, resolution_message, feature_faq, feature_memory, feature_citation, feature_contact_attributes`（欄位名對齊前端 `app/javascript/dashboard/components-next/captain/` 使用的 `config.*`）。關聯 `belongs_to :account`。

- [ ] **Step 1: Migration**

```ruby
class CreateCustomConciergeAssistants < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_assistants do |t|
      t.bigint :account_id, null: false
      t.string :name, null: false
      t.text :description
      t.jsonb :config, null: false, default: {}
      t.timestamps
    end
    add_index :custom_concierge_assistants, :account_id
  end
end
```

- [ ] **Step 2: 寫失敗測試**

```ruby
# spec/custom/models/custom/concierge/assistant_spec.rb
require 'rails_helper'

RSpec.describe Custom::Concierge::Assistant, type: :model do
  it { is_expected.to validate_presence_of(:name) }

  it 'belongs to an account' do
    assistant = create(:custom_concierge_assistant)
    expect(assistant.account).to be_present
  end

  it 'stores config as a hash' do
    assistant = create(:custom_concierge_assistant, config: { 'product_name' => 'X' })
    expect(assistant.reload.config['product_name']).to eq('X')
  end
end
```

Factory:

```ruby
# spec/factories/custom_concierge_assistants.rb
FactoryBot.define do
  factory :custom_concierge_assistant, class: 'Custom::Concierge::Assistant' do
    account
    sequence(:name) { |n| "Assistant #{n}" }
    config { {} }
  end
end
```

- [ ] **Step 3: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/models/custom/concierge/assistant_spec.rb`
Expected: FAIL（`uninitialized constant Custom::Concierge::Assistant`）

- [ ] **Step 4: Migrate + 建立模型**

```bash
eval "$(rbenv init -)" && bundle exec rails db:migrate
```

```ruby
# custom/app/models/custom/concierge/assistant.rb
class Custom::Concierge::Assistant < ApplicationRecord
  self.table_name = 'custom_concierge_assistants'

  belongs_to :account

  validates :name, presence: true
end
```

- [ ] **Step 5: 執行測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/models/custom/concierge/assistant_spec.rb`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add db/ custom/app/models/custom/concierge/assistant.rb spec/custom spec/factories
git commit -m "feat(concierge): add assistant model"
```

---

## Task 2: 助理關聯表與 Inbox concern

**Files:**
- Create: `db/migrate/<ts>_create_custom_concierge_assistant_inboxes.rb`
- Create: `custom/app/models/custom/concierge/assistant_inbox.rb`
- Create: `custom/app/models/custom/concerns/inbox.rb`
- Modify: `custom/app/models/custom/concierge/assistant.rb`（加 `has_many`）
- Create: `spec/custom/models/custom/concierge/assistant_inbox_spec.rb`

**Interfaces:**
- Consumes: `Custom::Concierge::Assistant`（Task 1）
- Produces: `Custom::Concierge::AssistantInbox(assistant_id, inbox_id)`，`inbox_id` unique。`Inbox#concierge_assistant` 回傳連結的助理（經 `Custom::Concerns::Inbox`）。`Assistant#inboxes` / `Assistant#assistant_inboxes`。

- [ ] **Step 1: Migration**

```ruby
class CreateCustomConciergeAssistantInboxes < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_assistant_inboxes do |t|
      t.bigint :assistant_id, null: false
      t.bigint :inbox_id, null: false
      t.timestamps
    end
    add_index :custom_concierge_assistant_inboxes, :assistant_id
    add_index :custom_concierge_assistant_inboxes, :inbox_id, unique: true
  end
end
```

- [ ] **Step 2: 寫失敗測試**

```ruby
# spec/custom/models/custom/concierge/assistant_inbox_spec.rb
require 'rails_helper'

RSpec.describe Custom::Concierge::AssistantInbox, type: :model do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }

  it 'links an assistant to an inbox' do
    link = described_class.create!(assistant: assistant, inbox: inbox)
    expect(assistant.reload.inboxes).to include(inbox)
    expect(inbox.reload.concierge_assistant).to eq(assistant)
    expect(link).to be_persisted
  end

  it 'enforces one assistant per inbox' do
    described_class.create!(assistant: assistant, inbox: inbox)
    other = create(:custom_concierge_assistant, account: account)
    expect { described_class.create!(assistant: other, inbox: inbox) }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end
end
```

- [ ] **Step 3: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/models/custom/concierge/assistant_inbox_spec.rb`
Expected: FAIL（常數未定義）

- [ ] **Step 4: Migrate + 建立模型與 concern**

```bash
eval "$(rbenv init -)" && bundle exec rails db:migrate
```

```ruby
# custom/app/models/custom/concierge/assistant_inbox.rb
class Custom::Concierge::AssistantInbox < ApplicationRecord
  self.table_name = 'custom_concierge_assistant_inboxes'

  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  belongs_to :inbox
end
```

```ruby
# custom/app/models/custom/concerns/inbox.rb
module Custom::Concerns::Inbox
  extend ActiveSupport::Concern

  included do
    has_one :concierge_assistant_inbox,
            class_name: 'Custom::Concierge::AssistantInbox',
            dependent: :destroy
    has_one :concierge_assistant,
            through: :concierge_assistant_inbox,
            source: :assistant
  end
end
```

在 `custom/app/models/custom/concierge/assistant.rb` 加：

```ruby
  has_many :assistant_inboxes, class_name: 'Custom::Concierge::AssistantInbox',
                               foreign_key: :assistant_id, dependent: :destroy
  has_many :inboxes, through: :assistant_inboxes
```

- [ ] **Step 5: 確認核心 Inbox 會 include 這個 concern**

Run: `grep -n "include_mod_with('Concerns::Inbox')" app/models/inbox.rb`
Expected: 有一行。若前置註記顯示 enterprise 也定義了 `Enterprise::Concerns::Inbox`，兩者會各自 include，不衝突（不同模組名）。若無該行，改在 `Custom::Concerns::Inbox` 於 initializer 中 `Inbox.include(Custom::Concerns::Inbox)`。

- [ ] **Step 6: 執行測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/models/custom/concierge/assistant_inbox_spec.rb`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add db/ custom/app/models spec/custom
git commit -m "feat(concierge): add assistant-inbox association"
```

---

## Task 3: Assistant + Inbox API（打通前端助理清單與設定）

**Files:**
- Create: `custom/app/controllers/custom/api/v1/accounts/captain/base_controller.rb`
- Create: `custom/app/controllers/custom/api/v1/accounts/captain/assistants_controller.rb`
- Create: `custom/app/controllers/custom/api/v1/accounts/captain/inboxes_controller.rb`
- Create: `custom/app/views/api/v1/accounts/captain/assistants/{index,show,create,update}.json.jbuilder`
- Create: `custom/app/views/api/v1/models/captain/_assistant.json.jbuilder`
- Create: `custom/app/views/api/v1/accounts/captain/inboxes/index.json.jbuilder`
- Modify: `custom/config/routes.rb`
- Create: `spec/custom/controllers/custom/api/v1/accounts/captain/assistants_controller_spec.rb`
- Create: `spec/custom/controllers/custom/api/v1/accounts/captain/inboxes_controller_spec.rb`

**Interfaces:**
- Consumes: Task 1、2 模型
- Produces: 端點 `GET/POST /api/v1/accounts/:account_id/captain/assistants`、`GET/PUT/DELETE .../assistants/:id`、`GET/POST .../assistants/:assistant_id/inboxes`、`DELETE .../assistants/:assistant_id/inboxes/:inbox_id`。JSON 每筆助理含 `id, name, description, config, created_at, updated_at`（欄位取自前端 `assistant.*` 使用處）。

> **契約來源**：實作前先讀前端 `app/javascript/dashboard/api/captain/assistant.js`、`inboxes.js` 與 `app/javascript/dashboard/store/captain/assistant.js`、`inboxes.js` 確認參數名（`page`、`searchKey`、`inbox.inbox_id`）與 store 讀取的欄位——前端是 JSON 格式的權威來源。enterprise jbuilder 可作為交叉參考，但欄位以前端實際讀取為準，且 jbuilder 自行重寫。

- [ ] **Step 1: 寫失敗的 request spec（assistants CRUD）**

```ruby
# spec/custom/controllers/.../assistants_controller_spec.rb
require 'rails_helper'

RSpec.describe 'Captain Assistants API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }

  describe 'GET /api/v1/accounts/:account_id/captain/assistants' do
    it 'returns the account assistants' do
      assistant = create(:custom_concierge_assistant, account: account)
      get "/api/v1/accounts/#{account.id}/captain/assistants",
          headers: admin.create_new_auth_token
      expect(response).to have_http_status(:success)
      body = response.parsed_body
      ids = (body['payload'] || body).map { |a| a['id'] }
      expect(ids).to include(assistant.id)
    end
  end

  describe 'POST .../captain/assistants' do
    it 'creates an assistant' do
      params = { assistant: { name: 'Sales', description: 'd',
                              config: { product_name: 'Pkg' } } }
      expect do
        post "/api/v1/accounts/#{account.id}/captain/assistants",
             params: params, headers: admin.create_new_auth_token
      end.to change(Custom::Concierge::Assistant, :count).by(1)
      expect(response).to have_http_status(:success)
      expect(response.parsed_body['config']['product_name']).to eq('Pkg')
    end
  end
end
```

> 先讀 store 確認 index 回傳格式是「陣列」或「`{payload:[...] , meta:{}}`」，據此固定 spec 斷言與 jbuilder（下方以 payload/meta 版本實作，若 store 直接吃陣列則移除 meta 包裝）。

- [ ] **Step 2: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/controllers/custom/api/v1/accounts/captain/assistants_controller_spec.rb`
Expected: FAIL（路由不存在 → 404/Routing error）

- [ ] **Step 3: 路由**

```ruby
# custom/config/routes.rb
Rails.application.routes.draw do
  scope 'api/v1/accounts/:account_id', module: 'custom/api/v1/accounts' do
    namespace :captain do
      resources :assistants, only: [:index, :show, :create, :update, :destroy] do
        member { post :playground }
        resources :inboxes, only: [:index, :create, :destroy]
      end
      resources :documents, only: [:index, :show, :create, :destroy] do
        member { post :sync }
      end
      resources :assistant_responses, only: [:index, :show, :update, :destroy]
    end
  end
end
```

- [ ] **Step 4: Base controller（沿用核心認證/授權慣例）**

先看核心一個既有 controller 的父類與 before_action：

Run: `sed -n 1,30p app/controllers/api/v1/accounts/base_controller.rb`

```ruby
# custom/app/controllers/custom/api/v1/accounts/captain/base_controller.rb
class Custom::Api::V1::Accounts::Captain::BaseController < Api::V1::Accounts::BaseController
  before_action :current_account
end
```

- [ ] **Step 5: Assistants controller**

```ruby
# custom/app/controllers/custom/api/v1/accounts/captain/assistants_controller.rb
class Custom::Api::V1::Accounts::Captain::AssistantsController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action :set_assistant, only: [:show, :update, :destroy]

  def index
    @assistants = Current.account.custom_concierge_assistants
                         .order(created_at: :desc)
                         .page(params[:page])
    @assistants = @assistants.where('name ILIKE ?', "%#{params[:searchKey]}%") if params[:searchKey].present?
  end

  def show; end

  def create
    @assistant = Current.account.custom_concierge_assistants.create!(assistant_params)
    render :show
  end

  def update
    @assistant.update!(assistant_params)
    render :show
  end

  def destroy
    @assistant.destroy!
    head :ok
  end

  private

  def set_assistant
    @assistant = Current.account.custom_concierge_assistants.find(params[:id])
  end

  def assistant_params
    params.require(:assistant).permit(:name, :description, config: {})
  end
end
```

在核心 `app/models/account.rb` 需要 `has_many :custom_concierge_assistants`。因不改核心檔案，改用 concern：新增 `custom/app/models/custom/concerns/account.rb` 定義該關聯，並確認核心 `Account` 有 `include_mod_with('Concerns::Account')`（`grep -n "include_mod_with('Concerns::Account')" app/models/account.rb`；若無，於 `custom/config/initializers/` 加 `Account.include(Custom::Concerns::Account)`）。

```ruby
# custom/app/models/custom/concerns/account.rb
module Custom::Concerns::Account
  extend ActiveSupport::Concern
  included do
    has_many :custom_concierge_assistants,
             class_name: 'Custom::Concierge::Assistant', dependent: :destroy_async
  end
end
```

- [ ] **Step 6: jbuilder（欄位對齊前端）**

```ruby
# custom/app/views/api/v1/models/captain/_assistant.json.jbuilder
json.id resource.id
json.name resource.name
json.description resource.description
json.config resource.config
json.created_at resource.created_at.to_i
json.updated_at resource.updated_at.to_i
```

```ruby
# index.json.jbuilder
json.payload do
  json.array! @assistants do |assistant|
    json.partial! 'api/v1/models/captain/assistant', resource: assistant
  end
end
json.meta do
  json.total_count @assistants.total_count
  json.page params[:page] || 1
end
```

```ruby
# show.json.jbuilder / create.json.jbuilder / update.json.jbuilder（三檔內容相同）
json.partial! 'api/v1/models/captain/assistant', resource: @assistant
```

- [ ] **Step 7: 執行 assistants 測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/controllers/custom/api/v1/accounts/captain/assistants_controller_spec.rb`
Expected: PASS（若 store 吃純陣列，調整 index.jbuilder 去掉 payload 包裝並同步 spec）

- [ ] **Step 8: Inboxes controller + spec + jbuilder**

```ruby
# spec：連結與解除
require 'rails_helper'
RSpec.describe 'Captain Inboxes API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }

  it 'links and lists inboxes' do
    post "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes",
         params: { inbox: { inbox_id: inbox.id } }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)

    get "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes",
        headers: admin.create_new_auth_token
    expect(response.parsed_body.to_json).to include(inbox.name)
  end

  it 'unlinks an inbox' do
    Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
    delete "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes/#{inbox.id}",
           headers: admin.create_new_auth_token
    expect(assistant.reload.inboxes).to be_empty
  end
end
```

```ruby
# custom/app/controllers/.../captain/inboxes_controller.rb
class Custom::Api::V1::Accounts::Captain::InboxesController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action :set_assistant

  def index
    @inboxes = @assistant.inboxes
  end

  def create
    inbox = Current.account.inboxes.find(params.require(:inbox).require(:inbox_id))
    Custom::Concierge::AssistantInbox.create!(assistant: @assistant, inbox: inbox)
    @inboxes = @assistant.reload.inboxes
    render :index
  end

  def destroy
    @assistant.assistant_inboxes.where(inbox_id: params[:id]).destroy_all
    head :ok
  end

  private

  def set_assistant
    @assistant = Current.account.custom_concierge_assistants.find(params[:assistant_id])
  end
end
```

```ruby
# custom/app/views/api/v1/accounts/captain/inboxes/index.json.jbuilder
json.array! @inboxes do |inbox|
  json.id inbox.id
  json.name inbox.name
  json.channel_type inbox.channel_type
end
```

- [ ] **Step 9: 執行 inboxes 測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/controllers/custom/api/v1/accounts/captain/inboxes_controller_spec.rb`
Expected: PASS

- [ ] **Step 10: Commit**

```bash
git add custom/ spec/custom
git commit -m "feat(concierge): assistants and inboxes API"
```

---

## Task 4: Document 與 Response 模型（含 pgvector）

**Files:**
- Create: `db/migrate/<ts>_create_custom_concierge_documents.rb`
- Create: `db/migrate/<ts>_create_custom_concierge_responses.rb`
- Create: `custom/app/models/custom/concierge/document.rb`
- Create: `custom/app/models/custom/concierge/response.rb`
- Create: `spec/factories/custom_concierge_documents.rb`
- Create: `spec/factories/custom_concierge_responses.rb`
- Create: `spec/custom/models/custom/concierge/document_spec.rb`
- Create: `spec/custom/models/custom/concierge/response_spec.rb`

**Interfaces:**
- Consumes: Assistant（Task 1）
- Produces:
  - `Custom::Concierge::Document(account_id, assistant_id, external_link, name, content, status)`；`status` enum `in_progress/available/failed`。
  - `Custom::Concierge::Response(account_id, assistant_id, question, answer, embedding(vector 1536), status, documentable(polymorphic))`；`status` enum `pending/approved`；scope `approved`；`has_neighbors :embedding`。

- [ ] **Step 1: 確認 pgvector extension 已啟用**

Run: `grep -rn "enable_extension.*vector\|CREATE EXTENSION.*vector" db/ | head`
Expected: 有啟用。若無，migration 內加 `enable_extension 'vector'`。

- [ ] **Step 2: Migrations**

```ruby
class CreateCustomConciergeDocuments < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_documents do |t|
      t.bigint :account_id, null: false
      t.bigint :assistant_id, null: false
      t.string :external_link, null: false
      t.string :name
      t.text :content
      t.integer :status, null: false, default: 0
      t.timestamps
    end
    add_index :custom_concierge_documents, :assistant_id
    add_index :custom_concierge_documents, [:assistant_id, :external_link], unique: true
  end
end
```

```ruby
class CreateCustomConciergeResponses < ActiveRecord::Migration[7.0]
  def change
    enable_extension 'vector' unless extension_enabled?('vector')
    create_table :custom_concierge_responses do |t|
      t.bigint :account_id, null: false
      t.bigint :assistant_id, null: false
      t.text :question, null: false
      t.text :answer, null: false
      t.integer :status, null: false, default: 0
      t.references :documentable, polymorphic: true, null: true
      t.column :embedding, :vector, limit: 1536
      t.timestamps
    end
    add_index :custom_concierge_responses, :assistant_id
  end
end
```

- [ ] **Step 3: 寫失敗測試**

```ruby
# spec/custom/models/custom/concierge/document_spec.rb
require 'rails_helper'
RSpec.describe Custom::Concierge::Document, type: :model do
  it { is_expected.to validate_presence_of(:external_link) }
  it 'defaults to in_progress' do
    expect(create(:custom_concierge_document).status).to eq('in_progress')
  end
end
```

```ruby
# spec/custom/models/custom/concierge/response_spec.rb
require 'rails_helper'
RSpec.describe Custom::Concierge::Response, type: :model do
  it 'defaults to pending' do
    expect(create(:custom_concierge_response).status).to eq('pending')
  end
  it 'exposes an approved scope' do
    approved = create(:custom_concierge_response, status: :approved)
    create(:custom_concierge_response, status: :pending)
    expect(described_class.approved).to eq([approved])
  end
end
```

Factories：

```ruby
# spec/factories/custom_concierge_documents.rb
FactoryBot.define do
  factory :custom_concierge_document, class: 'Custom::Concierge::Document' do
    account
    assistant { association :custom_concierge_assistant, account: account }
    sequence(:external_link) { |n| "https://example.com/doc-#{n}" }
    name { 'Doc' }
  end
end
```

```ruby
# spec/factories/custom_concierge_responses.rb
FactoryBot.define do
  factory :custom_concierge_response, class: 'Custom::Concierge::Response' do
    account
    assistant { association :custom_concierge_assistant, account: account }
    question { 'How much?' }
    answer { 'It depends.' }
  end
end
```

- [ ] **Step 4: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/models/custom/concierge/document_spec.rb spec/custom/models/custom/concierge/response_spec.rb`
Expected: FAIL（常數未定義）

- [ ] **Step 5: Migrate + 模型**

```bash
eval "$(rbenv init -)" && bundle exec rails db:migrate
```

```ruby
# custom/app/models/custom/concierge/document.rb
class Custom::Concierge::Document < ApplicationRecord
  self.table_name = 'custom_concierge_documents'

  belongs_to :account
  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  has_many :responses, as: :documentable,
                       class_name: 'Custom::Concierge::Response', dependent: :destroy_async

  enum status: { in_progress: 0, available: 1, failed: 2 }

  validates :external_link, presence: true
end
```

```ruby
# custom/app/models/custom/concierge/response.rb
class Custom::Concierge::Response < ApplicationRecord
  self.table_name = 'custom_concierge_responses'

  has_neighbors :embedding

  belongs_to :account
  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  belongs_to :documentable, polymorphic: true, optional: true

  enum status: { pending: 0, approved: 1 }

  validates :question, :answer, presence: true
end
```

- [ ] **Step 6: 執行測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/models/custom/concierge/document_spec.rb spec/custom/models/custom/concierge/response_spec.rb`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add db/ custom/app/models spec/
git commit -m "feat(concierge): add document and response models with pgvector"
```

---

## Task 5: LLM client（chat + embedding 封裝）

**Files:**
- Create: `custom/lib/custom/concierge/llm_client.rb`
- Create: `spec/custom/lib/custom/concierge/llm_client_spec.rb`

**Interfaces:**
- Consumes: 核心 `Llm::Config`（MIT）
- Produces:
  - `Custom::Concierge::LlmClient.new.embed(text) -> Array<Float>(1536)`
  - `Custom::Concierge::LlmClient.new.chat(system:, messages:, schema:) -> Hash`（依 schema 解析後的結構化結果）
  - 金鑰缺失時 `chat`/`embed` 拋 `Custom::Concierge::LlmClient::NotConfiguredError`

> **契約來源**：讀 `lib/llm/config.rb`（已知）與 RubyLLM 說明；embedding 模型用 `text-embedding-3-small`（1536 維，對齊表定義）。

- [ ] **Step 1: 寫失敗測試（stub RubyLLM）**

```ruby
# spec/custom/lib/custom/concierge/llm_client_spec.rb
require 'rails_helper'

RSpec.describe Custom::Concierge::LlmClient do
  let(:client) { described_class.new(api_key: 'test-key') }

  it 'returns an embedding vector' do
    fake = instance_double('RubyLLM::Embedding', vectors: Array.new(1536, 0.1))
    allow(RubyLLM).to receive(:embed).and_return(fake)
    expect(client.embed('hello').length).to eq(1536)
  end

  it 'raises when api key missing' do
    allow(Llm::Config).to receive(:system_api_key).and_return(nil)
    expect { described_class.new.embed('x') }
      .to raise_error(described_class::NotConfiguredError)
  end
end
```

- [ ] **Step 2: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/lib/custom/concierge/llm_client_spec.rb`
Expected: FAIL（常數未定義）

- [ ] **Step 3: 實作**

```ruby
# custom/lib/custom/concierge/llm_client.rb
class Custom::Concierge::LlmClient
  class NotConfiguredError < StandardError; end

  EMBEDDING_MODEL = 'text-embedding-3-small'.freeze
  CHAT_MODEL = 'gpt-4.1-mini'.freeze

  def initialize(api_key: nil)
    @api_key = api_key || Llm::Config.send(:system_api_key)
    raise NotConfiguredError, 'OpenAI API key not configured' if @api_key.blank?

    Llm::Config.initialize!
  end

  def embed(text)
    RubyLLM.embed(text, model: EMBEDDING_MODEL).vectors
  end

  # schema: 一個 RubyLLM::Schema 子類
  def chat(system:, messages:, schema:)
    chat = RubyLLM.chat(model: CHAT_MODEL)
    chat.with_instructions(system)
    chat.with_schema(schema)
    messages.each { |m| chat.add_message(role: m[:role], content: m[:content]) }
    response = chat.complete
    response.content
  end
end
```

> 若 `Llm::Config#system_api_key` 為 private，改在 `LlmClient` 內用 `InstallationConfig.find_by(name: 'CAPTAIN_OPEN_AI_API_KEY')&.value`（與核心同來源），避免 `send`。實作時擇一並讓測試通過。

- [ ] **Step 4: 執行測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/lib/custom/concierge/llm_client_spec.rb`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add custom/lib spec/custom/lib
git commit -m "feat(concierge): add LLM client wrapper"
```

---

## Task 6: 文件攝取 job + Documents API

**Files:**
- Create: `custom/app/jobs/custom/concierge/document_ingestion_job.rb`
- Create: `custom/app/services/custom/concierge/page_fetcher_service.rb`
- Create: `custom/app/services/custom/concierge/faq_extractor_service.rb`
- Create: `custom/app/controllers/custom/api/v1/accounts/captain/documents_controller.rb`
- Create: `custom/app/views/api/v1/accounts/captain/documents/{index,show,create}.json.jbuilder`
- Create: `custom/app/views/api/v1/models/captain/_document.json.jbuilder`
- Create: `spec/custom/jobs/custom/concierge/document_ingestion_job_spec.rb`
- Create: `spec/custom/controllers/.../documents_controller_spec.rb`

**Interfaces:**
- Consumes: Document/Response（Task 4）、LlmClient（Task 5）
- Produces:
  - `Custom::Concierge::DocumentIngestionJob.perform_later(document_id)`：抓頁→清洗→產生 FAQ（`approved`）→逐筆 embedding→文件標 `available`；任一步失敗→標 `failed`。
  - `Custom::Concierge::PageFetcherService.new(url).call -> String`（純文字）
  - `Custom::Concierge::FaqExtractorService.new(content, llm_client).call -> Array<Hash{question:,answer:}>`
  - 端點 `GET/POST/DELETE /captain/documents`、`POST /captain/documents/:id/sync`

- [ ] **Step 1: 寫失敗 job 測試（stub 抓取與 LLM）**

```ruby
# spec/custom/jobs/custom/concierge/document_ingestion_job_spec.rb
require 'rails_helper'

RSpec.describe Custom::Concierge::DocumentIngestionJob, type: :job do
  let(:document) { create(:custom_concierge_document) }

  before do
    allow_any_instance_of(Custom::Concierge::PageFetcherService)
      .to receive(:call).and_return('clean text')
    allow_any_instance_of(Custom::Concierge::FaqExtractorService)
      .to receive(:call).and_return([{ question: 'Q', answer: 'A' }])
    allow_any_instance_of(Custom::Concierge::LlmClient)
      .to receive(:embed).and_return(Array.new(1536, 0.1))
  end

  it 'ingests content into approved responses and marks available' do
    expect { described_class.perform_now(document.id) }
      .to change { document.assistant.responses.approved.count }.by(1)
    expect(document.reload).to be_available
  end

  it 'marks failed when fetching raises' do
    allow_any_instance_of(Custom::Concierge::PageFetcherService)
      .to receive(:call).and_raise(StandardError)
    described_class.perform_now(document.id)
    expect(document.reload).to be_failed
  end
end
```

（`document.assistant.responses` 需在 Assistant 加 `has_many :responses, class_name: 'Custom::Concierge::Response', foreign_key: :assistant_id`；於本 Task Step 3 一併補上。）

- [ ] **Step 2: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/jobs/custom/concierge/document_ingestion_job_spec.rb`
Expected: FAIL（常數未定義）

- [ ] **Step 3: 服務與 job**

```ruby
# custom/app/services/custom/concierge/page_fetcher_service.rb
class Custom::Concierge::PageFetcherService
  def initialize(url)
    @url = url
  end

  def call
    html = HTTParty.get(@url, timeout: 15).body
    doc = Nokogiri::HTML(html)
    doc.css('script, style, nav, footer').remove
    doc.text.gsub(/\s+/, ' ').strip
  end
end
```

> 先確認核心已有 `httparty`/`nokogiri`：`grep -nE "httparty|nokogiri" Gemfile`。皆為 Chatwoot 既有依賴。

```ruby
# custom/app/services/custom/concierge/faq_extractor_service.rb
class Custom::Concierge::FaqExtractorService
  class FaqSchema < RubyLLM::Schema
    array :faqs do
      object do
        string :question
        string :answer
      end
    end
  end

  def initialize(content, llm_client)
    @content = content
    @llm = llm_client
  end

  def call
    result = @llm.chat(
      system: '你是知識庫整理助手。將提供的內容拆解成精簡的問答對，只根據內容本身，不得杜撰。',
      messages: [{ role: :user, content: @content }],
      schema: FaqSchema
    )
    (result['faqs'] || result[:faqs]).map { |f| { question: f['question'], answer: f['answer'] } }
  end
end
```

```ruby
# custom/app/jobs/custom/concierge/document_ingestion_job.rb
class Custom::Concierge::DocumentIngestionJob < ApplicationJob
  queue_as :low

  def perform(document_id)
    document = Custom::Concierge::Document.find(document_id)
    document.update!(status: :in_progress)
    document.responses.destroy_all

    llm = Custom::Concierge::LlmClient.new
    content = Custom::Concierge::PageFetcherService.new(document.external_link).call
    faqs = Custom::Concierge::FaqExtractorService.new(content, llm).call

    faqs.each do |faq|
      document.responses.create!(
        account_id: document.account_id,
        assistant: document.assistant,
        question: faq[:question],
        answer: faq[:answer],
        status: :approved,
        embedding: llm.embed(faq[:question])
      )
    end

    document.update!(content: content, status: :available)
  rescue StandardError => e
    Rails.logger.error("[Concierge] ingestion failed for #{document_id}: #{e.message}")
    document&.update(status: :failed)
  end
end
```

在 `assistant.rb` 補：`has_many :responses, class_name: 'Custom::Concierge::Response', foreign_key: :assistant_id, dependent: :destroy_async`。

- [ ] **Step 4: 執行 job 測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/jobs/custom/concierge/document_ingestion_job_spec.rb`
Expected: PASS

- [ ] **Step 5: Documents controller + jbuilder + spec**

```ruby
# spec/custom/controllers/.../documents_controller_spec.rb
require 'rails_helper'
RSpec.describe 'Captain Documents API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }

  it 'creates a document and enqueues ingestion' do
    expect(Custom::Concierge::DocumentIngestionJob).to receive(:perform_later)
    post "/api/v1/accounts/#{account.id}/captain/documents",
         params: { assistant_id: assistant.id,
                   document: { external_link: 'https://example.com/x' } },
         headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(Custom::Concierge::Document.count).to eq(1)
  end

  it 'lists documents filtered by assistant' do
    create(:custom_concierge_document, account: account, assistant: assistant)
    get "/api/v1/accounts/#{account.id}/captain/documents",
        params: { assistant_id: assistant.id }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
  end
end
```

```ruby
# custom/app/controllers/.../captain/documents_controller.rb
class Custom::Api::V1::Accounts::Captain::DocumentsController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action :set_document, only: [:show, :destroy, :sync]

  def index
    @documents = Custom::Concierge::Document.where(account_id: Current.account.id)
    @documents = @documents.where(assistant_id: params[:assistant_id]) if params[:assistant_id].present?
    @documents = @documents.where('name ILIKE ?', "%#{params[:search_key]}%") if params[:search_key].present?
    @documents = @documents.order(created_at: :desc).page(params[:page])
  end

  def show; end

  def create
    assistant = Current.account.custom_concierge_assistants.find(params[:assistant_id])
    @document = Custom::Concierge::Document.create!(
      account_id: Current.account.id, assistant: assistant,
      external_link: document_params[:external_link], name: document_params[:name]
    )
    Custom::Concierge::DocumentIngestionJob.perform_later(@document.id)
    render :show
  end

  def sync
    Custom::Concierge::DocumentIngestionJob.perform_later(@document.id)
    render :show
  end

  def destroy
    @document.destroy!
    head :ok
  end

  private

  def set_document
    @document = Custom::Concierge::Document.where(account_id: Current.account.id).find(params[:id])
  end

  def document_params
    params.require(:document).permit(:external_link, :name)
  end
end
```

```ruby
# _document.json.jbuilder（欄位對齊前端 document.*）
json.id resource.id
json.name resource.name
json.external_link resource.external_link
json.status resource.status
json.created_at resource.created_at.to_i
json.assistant do
  json.partial! 'api/v1/models/captain/assistant', resource: resource.assistant
end
```

```ruby
# index.json.jbuilder
json.payload do
  json.array!(@documents) { |d| json.partial! 'api/v1/models/captain/document', resource: d }
end
json.meta do
  json.total_count @documents.total_count
  json.page params[:page] || 1
end
# show.json.jbuilder
json.partial! 'api/v1/models/captain/document', resource: @document
```

- [ ] **Step 6: 執行 documents 測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/controllers/custom/api/v1/accounts/captain/documents_controller_spec.rb`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add custom/ spec/custom
git commit -m "feat(concierge): document ingestion job and documents API"
```

---

## Task 7: 檢索 + 回覆生成服務

**Files:**
- Create: `custom/app/services/custom/concierge/retrieval_service.rb`
- Create: `custom/app/services/custom/concierge/response_builder_service.rb`
- Create: `spec/custom/services/custom/concierge/retrieval_service_spec.rb`
- Create: `spec/custom/services/custom/concierge/response_builder_service_spec.rb`

**Interfaces:**
- Consumes: Response（Task 4）、LlmClient（Task 5）
- Produces:
  - `Custom::Concierge::RetrievalService.new(assistant, llm).top_matches(query, limit: 5) -> Array<Response>`（僅 approved，依 embedding 相似度）
  - `Custom::Concierge::ResponseBuilderService.new(assistant:, history:, llm:).generate -> { reply:, handoff:, handoff_summary: }`（history 為 `[{role:, content:}]`）

- [ ] **Step 1: 寫失敗測試**

```ruby
# retrieval_service_spec.rb
require 'rails_helper'
RSpec.describe Custom::Concierge::RetrievalService do
  let(:assistant) { create(:custom_concierge_assistant) }
  let(:llm) { instance_double(Custom::Concierge::LlmClient, embed: Array.new(1536, 0.1)) }

  it 'returns only approved responses of the assistant' do
    approved = create(:custom_concierge_response, assistant: assistant,
                      status: :approved, embedding: Array.new(1536, 0.1))
    create(:custom_concierge_response, assistant: assistant, status: :pending,
           embedding: Array.new(1536, 0.1))
    result = described_class.new(assistant, llm).top_matches('q', limit: 5)
    expect(result).to include(approved)
    expect(result.select(&:pending?)).to be_empty
  end
end
```

```ruby
# response_builder_service_spec.rb
require 'rails_helper'
RSpec.describe Custom::Concierge::ResponseBuilderService do
  let(:assistant) { create(:custom_concierge_assistant, config: { 'product_name' => 'Pkg' }) }
  let(:llm) { instance_double(Custom::Concierge::LlmClient) }

  before do
    allow_any_instance_of(Custom::Concierge::RetrievalService)
      .to receive(:top_matches).and_return([])
    allow(llm).to receive(:chat).and_return(
      { 'reply' => 'Hi', 'handoff' => true, 'handoff_summary' => 'wants a demo' }
    )
  end

  it 'returns a normalized result hash' do
    result = described_class.new(assistant: assistant,
                                 history: [{ role: :user, content: 'hello' }],
                                 llm: llm).generate
    expect(result[:reply]).to eq('Hi')
    expect(result[:handoff]).to be(true)
    expect(result[:handoff_summary]).to eq('wants a demo')
  end
end
```

- [ ] **Step 2: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/services/custom/concierge/retrieval_service_spec.rb spec/custom/services/custom/concierge/response_builder_service_spec.rb`
Expected: FAIL（常數未定義）

- [ ] **Step 3: 實作**

```ruby
# custom/app/services/custom/concierge/retrieval_service.rb
class Custom::Concierge::RetrievalService
  def initialize(assistant, llm = Custom::Concierge::LlmClient.new)
    @assistant = assistant
    @llm = llm
  end

  def top_matches(query, limit: 5)
    vector = @llm.embed(query)
    @assistant.responses.approved
              .nearest_neighbors(:embedding, vector, distance: 'cosine')
              .first(limit)
  end
end
```

```ruby
# custom/app/services/custom/concierge/response_builder_service.rb
class Custom::Concierge::ResponseBuilderService
  class ReplySchema < RubyLLM::Schema
    string :reply
    boolean :handoff
    string :handoff_summary
  end

  def initialize(assistant:, history:, llm: Custom::Concierge::LlmClient.new)
    @assistant = assistant
    @history = history
    @llm = llm
  end

  def generate
    matches = Custom::Concierge::RetrievalService.new(@assistant, @llm)
                                                 .top_matches(last_user_message)
    raw = @llm.chat(system: system_prompt(matches), messages: @history, schema: ReplySchema)
    {
      reply: raw['reply'] || raw[:reply],
      handoff: raw['handoff'] || raw[:handoff] || false,
      handoff_summary: raw['handoff_summary'] || raw[:handoff_summary]
    }
  end

  private

  def last_user_message
    @history.reverse.find { |m| m[:role].to_s == 'user' }&.dig(:content).to_s
  end

  def config
    @assistant.config || {}
  end

  def system_prompt(matches)
    knowledge = matches.map { |m| "Q: #{m.question}\nA: #{m.answer}" }.join("\n\n")
    <<~PROMPT
      你是「#{config['product_name'] || @assistant.name}」的客服助理。
      #{config['instructions']}
      只根據以下已知資訊回答，不得杜撰；資訊不足或客戶表達明確購買/洽談意願時，
      將 handoff 設為 true，並在 handoff_summary 用一到兩句話摘要客戶需求。
      #{config['handoff_message'].present? ? "轉接時的招呼語參考：#{config['handoff_message']}" : ''}

      已知資訊：
      #{knowledge.presence || '（目前沒有相關資料）'}
    PROMPT
  end
end
```

- [ ] **Step 4: 執行測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/services/custom/concierge/retrieval_service_spec.rb spec/custom/services/custom/concierge/response_builder_service_spec.rb`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add custom/app/services spec/custom/services
git commit -m "feat(concierge): retrieval and response builder services"
```

---

## Task 8: 自動回覆掛鉤 + 回覆 job + session

**Files:**
- Create: `db/migrate/<ts>_create_custom_concierge_conversation_sessions.rb`
- Create: `custom/app/models/custom/concierge/conversation_session.rb`
- Create: `custom/app/services/custom/message_templates/hook_execution_service.rb`
- Create: `custom/app/jobs/custom/concierge/response_job.rb`
- Create: `spec/custom/models/custom/concierge/conversation_session_spec.rb`
- Create: `spec/custom/services/custom/message_templates/hook_execution_service_spec.rb`
- Create: `spec/custom/jobs/custom/concierge/response_job_spec.rb`

**Interfaces:**
- Consumes: ResponseBuilderService（Task 7）、Inbox#concierge_assistant（Task 2）、核心 `Conversation#bot_handoff!`
- Produces:
  - `Custom::Concierge::ConversationSession(account_id, assistant_id, conversation_id, status)`；enum `active/resolved/handed_off/failed`；`conversation_id` unique。
  - 掛鉤在「收件匣有助理 + 對話 pending + 訊息 incoming」時 `perform_later` 回覆 job。
  - `Custom::Concierge::ResponseJob.perform_later(message_id)`：生成回覆→發訊；`handoff`→私人備註 + `bot_handoff!`；失敗→轉真人 + 通用訊息。

- [ ] **Step 1: Migration + session 模型 + 測試**

```ruby
class CreateCustomConciergeConversationSessions < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_conversation_sessions do |t|
      t.bigint :account_id, null: false
      t.bigint :assistant_id, null: false
      t.bigint :conversation_id, null: false
      t.integer :status, null: false, default: 0
      t.timestamps
    end
    add_index :custom_concierge_conversation_sessions, :conversation_id, unique: true
  end
end
```

```ruby
# custom/app/models/custom/concierge/conversation_session.rb
class Custom::Concierge::ConversationSession < ApplicationRecord
  self.table_name = 'custom_concierge_conversation_sessions'
  belongs_to :account
  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  belongs_to :conversation
  enum status: { active: 0, resolved: 1, handed_off: 2, failed: 3 }
end
```

```ruby
# spec/custom/models/custom/concierge/conversation_session_spec.rb
require 'rails_helper'
RSpec.describe Custom::Concierge::ConversationSession, type: :model do
  it 'defaults to active' do
    account = create(:account)
    assistant = create(:custom_concierge_assistant, account: account)
    conversation = create(:conversation, account: account)
    session = described_class.create!(account: account, assistant: assistant, conversation: conversation)
    expect(session.status).to eq('active')
  end
end
```

Run migrate + spec：
`eval "$(rbenv init -)" && bundle exec rails db:migrate && bundle exec rspec spec/custom/models/custom/concierge/conversation_session_spec.rb`
Expected: PASS

- [ ] **Step 2: 寫失敗掛鉤測試**

先確認核心觸發點與 prepend 慣例：
Run: `grep -n "HookExecutionService\|prepend_mod_with" app/services/message_templates/hook_execution_service.rb app/models/message.rb`

```ruby
# spec/custom/services/custom/message_templates/hook_execution_service_spec.rb
require 'rails_helper'
RSpec.describe MessageTemplates::HookExecutionService do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :pending) }

  before { Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox) }

  it 'enqueues response job for incoming message on pending conversation' do
    expect(Custom::Concierge::ResponseJob).to receive(:perform_later)
    message = create(:message, account: account, inbox: inbox,
                     conversation: conversation, message_type: :incoming)
    described_class.new(message: message).perform
  end

  it 'does not enqueue when inbox has no assistant' do
    other_inbox = create(:inbox, account: account)
    other_conv = create(:conversation, account: account, inbox: other_inbox, status: :pending)
    expect(Custom::Concierge::ResponseJob).not_to receive(:perform_later)
    message = create(:message, account: account, inbox: other_inbox,
                     conversation: other_conv, message_type: :incoming)
    described_class.new(message: message).perform
  end
end
```

- [ ] **Step 3: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/services/custom/message_templates/hook_execution_service_spec.rb`
Expected: FAIL（未掛鉤 / ResponseJob 未定義）

- [ ] **Step 4: 掛鉤模組**

```ruby
# custom/app/services/custom/message_templates/hook_execution_service.rb
module Custom::MessageTemplates::HookExecutionService
  def trigger_templates
    super
    trigger_concierge_response
  end

  private

  def trigger_concierge_response
    return unless message.incoming?
    return unless conversation.pending?

    assistant = conversation.inbox.concierge_assistant
    return if assistant.blank?

    Custom::Concierge::ResponseJob.perform_later(message.id)
  end
end

MessageTemplates::HookExecutionService.prepend_mod_with(
  'MessageTemplates::HookExecutionService', with_class: Custom::MessageTemplates::HookExecutionService
)
```

> 以核心該檔尾端既有的 `prepend_mod_with('MessageTemplates::HookExecutionService')` 實際簽章為準；多半只需依賴核心那行 + 把本模組放對命名空間即可自動 prepend。若核心已呼叫 `prepend_mod_with`，本檔末端那行可移除，只留 module 定義。確認 `message`/`conversation` 為核心該 service 既有的存取子（`grep -n "def conversation\|def message\|attr_reader" app/services/message_templates/hook_execution_service.rb`）。

- [ ] **Step 5: Response job + 測試**

```ruby
# spec/custom/jobs/custom/concierge/response_job_spec.rb
require 'rails_helper'
RSpec.describe Custom::Concierge::ResponseJob, type: :job do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :pending) }
  let(:message) { create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming) }

  before { Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox) }

  it 'posts the AI reply' do
    allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
      .and_return({ reply: 'Hello', handoff: false, handoff_summary: nil })
    expect { described_class.perform_now(message.id) }
      .to change { conversation.messages.outgoing.count }.by(1)
    expect(conversation.messages.outgoing.last.content).to eq('Hello')
  end

  it 'creates a private note and hands off when flagged' do
    allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
      .and_return({ reply: 'Sure', handoff: true, handoff_summary: 'wants pricing' })
    described_class.perform_now(message.id)
    expect(conversation.messages.where(private: true).last.content).to include('wants pricing')
    expect(conversation.reload).not_to be_pending
  end

  it 'hands off without reply on failure' do
    allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
      .and_raise(StandardError)
    described_class.perform_now(message.id)
    expect(conversation.reload).not_to be_pending
  end
end
```

```ruby
# custom/app/jobs/custom/concierge/response_job.rb
class Custom::Concierge::ResponseJob < ApplicationJob
  queue_as :high

  def perform(message_id)
    message = Message.find(message_id)
    conversation = message.conversation
    assistant = conversation.inbox.concierge_assistant
    return if assistant.blank?

    session = Custom::Concierge::ConversationSession.find_or_create_by!(conversation: conversation) do |s|
      s.account_id = conversation.account_id
      s.assistant = assistant
    end

    result = Custom::Concierge::ResponseBuilderService.new(
      assistant: assistant, history: history_for(conversation)
    ).generate

    post_reply(conversation, result[:reply]) if result[:reply].present?

    if result[:handoff]
      handoff!(conversation, result[:handoff_summary])
      session.handed_off!
    else
      session.active!
    end
  rescue StandardError => e
    Rails.logger.error("[Concierge] response job failed: #{e.message}")
    handoff!(conversation, nil, failure: true) if conversation
    session&.failed!
  end

  private

  def history_for(conversation)
    conversation.messages.where(private: false)
                .where(message_type: [:incoming, :outgoing])
                .order(:created_at)
                .map { |m| { role: m.incoming? ? :user : :assistant, content: m.content.to_s } }
  end

  def post_reply(conversation, content)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id,
      message_type: :outgoing, content: content
    )
  end

  def handoff!(conversation, summary, failure: false)
    note = failure ? I18n.t('concierge.handoff.failure_note') : summary
    if note.present?
      conversation.messages.create!(
        account_id: conversation.account_id, inbox_id: conversation.inbox_id,
        message_type: :outgoing, private: true, content: note
      )
    end
    post_reply(conversation, I18n.t('concierge.handoff.customer_message')) if failure
    conversation.bot_handoff!
  end
end
```

在 `config/locales/en.yml` 加：

```yaml
en:
  concierge:
    handoff:
      failure_note: "AI could not answer; handing off to a team member."
      customer_message: "Let me connect you with a team member."
```

> 確認 `Conversation#bot_handoff!` 存在：`grep -n "def bot_handoff" app/models/conversation.rb`。確認發訊建立方式與核心慣例一致（可比對 `grep -rn "messages.create" app/services | head`）。

- [ ] **Step 6: 執行掛鉤 + job 測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/services/custom/message_templates/hook_execution_service_spec.rb spec/custom/jobs/custom/concierge/response_job_spec.rb`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add db/ custom/ config/locales/en.yml spec/custom
git commit -m "feat(concierge): auto-reply hook, response job, and session tracking"
```

---

## Task 9: FAQ 學習 job + Responses（審核）API

**Files:**
- Create: `custom/app/listeners/custom/concierge_listener.rb`
- Create: `custom/app/jobs/custom/concierge/faq_learning_job.rb`
- Create: `custom/app/controllers/custom/api/v1/accounts/captain/assistant_responses_controller.rb`
- Create: `custom/app/views/api/v1/accounts/captain/assistant_responses/{index,show,update}.json.jbuilder`
- Create: `custom/app/views/api/v1/models/captain/_assistant_response.json.jbuilder`
- Create: `spec/custom/jobs/custom/concierge/faq_learning_job_spec.rb`
- Create: `spec/custom/controllers/.../assistant_responses_controller_spec.rb`

**Interfaces:**
- Consumes: Response（Task 4）、LlmClient/FaqExtractor（Task 5/6）、核心對話已解決事件
- Produces:
  - 對話 `resolved` → `Custom::Concierge::FaqLearningJob.perform_later(conversation_id)`：萃取問答對，以 `pending`（不 embedding）入庫。
  - `GET /captain/assistant_responses`（可依 `assistant_id/status/document_id/search` 過濾）、`GET .../:id`、`PUT .../:id`（核准→embedding；或編輯 question/answer）、`DELETE .../:id`。
  - 核准 = `PUT` 帶 `response: { status: 'approved' }`；controller 於核准時補算 embedding。

- [ ] **Step 1: FAQ 學習 job 測試**

```ruby
# spec/custom/jobs/custom/concierge/faq_learning_job_spec.rb
require 'rails_helper'
RSpec.describe Custom::Concierge::FaqLearningJob, type: :job do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }

  before do
    Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
    create(:message, account: account, inbox: inbox, conversation: conversation,
           message_type: :incoming, content: 'How much is it?')
    allow_any_instance_of(Custom::Concierge::FaqExtractorService)
      .to receive(:call).and_return([{ question: 'Price?', answer: '100' }])
  end

  it 'creates pending responses without embeddings' do
    expect { described_class.perform_now(conversation.id) }
      .to change { assistant.responses.pending.count }.by(1)
    expect(assistant.responses.pending.last.embedding).to be_nil
  end
end
```

- [ ] **Step 2: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/jobs/custom/concierge/faq_learning_job_spec.rb`
Expected: FAIL

- [ ] **Step 3: Listener + job**

先看核心事件常數與 listener 慣例：
Run: `grep -rn "conversation_resolved\|CONVERSATION_RESOLVED" app/listeners app/dispatchers config | head`

```ruby
# custom/app/listeners/custom/concierge_listener.rb
class Custom::ConciergeListener < BaseListener
  def conversation_resolved(event)
    conversation = extract_conversation_and_account(event)[0]
    return unless conversation.inbox.concierge_assistant

    Custom::Concierge::FaqLearningJob.perform_later(conversation.id)
  end
end
```

> 需確認 listener 註冊方式：`grep -rn "AsyncDispatcher\|listeners" config/initializers | head`。若核心用固定 listener 清單，於 `custom/config/initializers/` 內把 `Custom::ConciergeListener.instance` 加入對應 dispatcher 的 listeners。以核心實際註冊機制為準。

```ruby
# custom/app/jobs/custom/concierge/faq_learning_job.rb
class Custom::Concierge::FaqLearningJob < ApplicationJob
  queue_as :low

  def perform(conversation_id)
    conversation = Conversation.find(conversation_id)
    assistant = conversation.inbox.concierge_assistant
    return if assistant.blank?

    transcript = conversation.messages.where(private: false)
                             .where(message_type: [:incoming, :outgoing])
                             .order(:created_at).map(&:content).join("\n")
    return if transcript.blank?

    faqs = Custom::Concierge::FaqExtractorService.new(transcript, Custom::Concierge::LlmClient.new).call
    faqs.each do |faq|
      assistant.responses.create!(
        account_id: assistant.account_id, question: faq[:question],
        answer: faq[:answer], status: :pending,
        documentable: conversation
      )
    end
  rescue StandardError => e
    Rails.logger.error("[Concierge] faq learning failed for #{conversation_id}: #{e.message}")
  end
end
```

> `documentable: conversation` 需要 Response 的 polymorphic 接受 Conversation — 已由 Task 4 的 `belongs_to :documentable, polymorphic: true` 支援。

- [ ] **Step 4: 執行 job 測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/jobs/custom/concierge/faq_learning_job_spec.rb`
Expected: PASS

- [ ] **Step 5: Responses controller + spec**

```ruby
# spec/custom/controllers/.../assistant_responses_controller_spec.rb
require 'rails_helper'
RSpec.describe 'Captain Assistant Responses API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }

  it 'lists pending responses filtered by status' do
    create(:custom_concierge_response, account: account, assistant: assistant, status: :pending)
    get "/api/v1/accounts/#{account.id}/captain/assistant_responses",
        params: { assistant_id: assistant.id, status: 'pending' },
        headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
  end

  it 'approves a response and computes embedding' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant, status: :pending)
    allow_any_instance_of(Custom::Concierge::LlmClient).to receive(:embed).and_return(Array.new(1536, 0.1))
    put "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
        params: { assistant_response: { status: 'approved' } },
        headers: admin.create_new_auth_token
    expect(response_record.reload).to be_approved
    expect(response_record.embedding).to be_present
  end
end
```

```ruby
# custom/app/controllers/.../captain/assistant_responses_controller.rb
class Custom::Api::V1::Accounts::Captain::AssistantResponsesController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action :set_response, only: [:show, :update, :destroy]

  def index
    @responses = Custom::Concierge::Response.where(account_id: Current.account.id)
    @responses = @responses.where(assistant_id: params[:assistant_id]) if params[:assistant_id].present?
    @responses = @responses.where(status: params[:status]) if params[:status].present?
    @responses = @responses.where(documentable_type: 'Custom::Concierge::Document', documentable_id: params[:document_id]) if params[:document_id].present?
    @responses = @responses.where('question ILIKE :q OR answer ILIKE :q', q: "%#{params[:search]}%") if params[:search].present?
    @responses = @responses.order(created_at: :desc).page(params[:page])
  end

  def show; end

  def update
    @response.assign_attributes(response_params)
    @response.embedding = Custom::Concierge::LlmClient.new.embed(@response.question) if approving?
    @response.save!
    render :show
  end

  def destroy
    @response.destroy!
    head :ok
  end

  private

  def approving?
    response_params[:status] == 'approved' && !@response.approved?
  end

  def set_response
    @response = Custom::Concierge::Response.where(account_id: Current.account.id).find(params[:id])
  end

  def response_params
    params.require(:assistant_response).permit(:question, :answer, :status)
  end
end
```

```ruby
# _assistant_response.json.jbuilder
json.id resource.id
json.question resource.question
json.answer resource.answer
json.status resource.status
json.assistant_id resource.assistant_id
json.created_at resource.created_at.to_i
```

```ruby
# index.json.jbuilder
json.payload do
  json.array!(@responses) { |r| json.partial! 'api/v1/models/captain/assistant_response', resource: r }
end
json.meta do
  json.total_count @responses.total_count
  json.page params[:page] || 1
end
# show.json.jbuilder / update.json.jbuilder
json.partial! 'api/v1/models/captain/assistant_response', resource: @response
```

- [ ] **Step 6: 執行 responses 測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/controllers/custom/api/v1/accounts/captain/assistant_responses_controller_spec.rb`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add custom/ spec/custom
git commit -m "feat(concierge): FAQ learning job and responses approval API"
```

---

## Task 10: Playground 端點

**Files:**
- Modify: `custom/app/controllers/custom/api/v1/accounts/captain/assistants_controller.rb`（加 `playground`）
- Create: `custom/app/views/api/v1/accounts/captain/assistants/playground.json.jbuilder`
- Create: `spec/custom/controllers/.../assistants_playground_spec.rb`

**Interfaces:**
- Consumes: ResponseBuilderService（Task 7）
- Produces: `POST /captain/assistants/:id/playground`，body `{ message_content, message_history }`，回傳 `{ reply, handoff, handoff_summary }`，不建立任何 conversation/message。

> **契約來源**：前端 `assistant.js#playground` 送 `message_content` 與 `message_history`（已讀）。回傳欄位以前端 Playground 頁面渲染處為準。

- [ ] **Step 1: 寫失敗測試**

```ruby
# spec/custom/controllers/.../assistants_playground_spec.rb
require 'rails_helper'
RSpec.describe 'Captain Playground API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }

  it 'returns an AI reply without creating conversations' do
    allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
      .and_return({ reply: 'Test reply', handoff: false, handoff_summary: nil })
    expect do
      post "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/playground",
           params: { message_content: 'hi', message_history: [] },
           headers: admin.create_new_auth_token
    end.not_to change(Conversation, :count)
    expect(response.parsed_body['reply']).to eq('Test reply')
  end
end
```

- [ ] **Step 2: 執行測試確認失敗**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/controllers/custom/api/v1/accounts/captain/assistants_playground_spec.rb`
Expected: FAIL（action 未定義）

- [ ] **Step 3: 實作 action**

在 assistants_controller 加：

```ruby
  def playground
    assistant = Current.account.custom_concierge_assistants.find(params[:id])
    history = Array(params[:message_history]).map do |m|
      { role: m[:role] || m['role'] || 'user', content: m[:content] || m['content'] }
    end
    history << { role: 'user', content: params[:message_content] }
    @result = Custom::Concierge::ResponseBuilderService.new(assistant: assistant, history: history).generate
  end
```

```ruby
# playground.json.jbuilder
json.reply @result[:reply]
json.handoff @result[:handoff]
json.handoff_summary @result[:handoff_summary]
```

- [ ] **Step 4: 執行測試確認通過**

Run: `eval "$(rbenv init -)" && bundle exec rspec spec/custom/controllers/custom/api/v1/accounts/captain/assistants_playground_spec.rb`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add custom/ spec/custom
git commit -m "feat(concierge): playground endpoint"
```

---

## Task 11: 前端解閘門、品牌文案、隱藏第二期入口

**Files:**
- Modify: `app/javascript/dashboard/routes/dashboard/captain/captain.routes.js`
- Modify: `app/javascript/dashboard/components-next/captain/pageComponents/Paywall.vue`（或 `PageLayout.vue` 顯示判斷）
- Modify: `config/locales/en.json`
- Test: 手動瀏覽器驗證（本節無單元測試；前端行為以 preview 驗證）

**Interfaces:**
- Consumes: 全部後端端點
- Produces: 自架版在 `captain_integration` 旗標開啟時可正常進入助理清單、文件、審核、Playground；Copilot/Scenarios/自訂工具入口隱藏；介面文案為中性品牌名。

- [ ] **Step 1: 讀現況，找出付費牆閘門**

Run:
```bash
sed -n 1,60p app/javascript/dashboard/routes/dashboard/captain/captain.routes.js
grep -n "installationTypes\|INSTALLATION_TYPES\|Paywall\|shouldShowPaywall\|isEnterprise\|isCloud" app/javascript/dashboard/components-next/captain/pageComponents/Paywall.vue app/javascript/dashboard/components-next/captain/PageLayout.vue
```

- [ ] **Step 2: 移除 CLOUD/ENTERPRISE 限制**

在 `captain.routes.js` 各 route 的 `installationTypes` 陣列加入 `INSTALLATION_TYPES.COMMUNITY`（或移除該限制，僅保留 `featureFlag: FEATURE_FLAGS.CAPTAIN`）。Copilot/Scenarios/customTools 相關 route 移除或以 `meta.hidden` 隱藏其側邊欄入口（保留程式碼，第二期再開）。

具體：把
```js
installationTypes: [INSTALLATION_TYPES.CLOUD, INSTALLATION_TYPES.ENTERPRISE],
```
改為
```js
installationTypes: [INSTALLATION_TYPES.CLOUD, INSTALLATION_TYPES.ENTERPRISE, INSTALLATION_TYPES.COMMUNITY],
```
（先 `grep -n "COMMUNITY\|SELF_HOSTED" app/javascript/dashboard/constants/installationTypes.js` 確認常數名。）

- [ ] **Step 3: Paywall 顯示判斷**

在 Paywall/PageLayout 中，讓 `captain_integration` 功能旗標開啟時不顯示付費牆。以現有的 feature-flag 判斷（`useAccount`/`getFeatureFlag`）取代 installation-type 判斷；若付費牆完全不需要，於 PageLayout 直接讓內容區在旗標開啟時渲染。

- [ ] **Step 4: 品牌文案**

`grep -n "\"Captain\"\|Captain " config/locales/en.json` 找出使用者可見字串，改為中性名稱（預設「AI 助理」/「AI Assistant」）。僅改 `en.json`（依專案規範，其他語系由社群處理）。

- [ ] **Step 5: 啟功能旗標並用 preview 驗證**

- 開啟帳號旗標：
  `eval "$(rbenv init -)" && bundle exec rails runner "Account.find(1).enable_features('captain_integration'); Account.find(1).save!"`
- 用 preview 工具啟動 dev server，登入後進入 Captain 頁面，逐一驗證：
  1. 助理清單可新增/編輯助理
  2. 掛一個網址文件 → 狀態變 available（背景需 OpenAI 金鑰；無金鑰時驗證 failed 狀態與錯誤顯示）
  3. 連結一個網頁 widget 收件匣 → 對話問答 → 轉真人
  4. 對話標記已解決 → 審核頁出現 pending FAQ → 核准後影響後續回答
  5. Playground 可測試回答
- 用 preview_screenshot 留存助理清單與 Playground 畫面。

- [ ] **Step 6: Commit**

```bash
git add app/javascript config/locales/en.json
git commit -m "feat(concierge): unlock captain UI for self-hosted and rebrand"
```

---

## 收尾

- [ ] 全套測試：`eval "$(rbenv init -)" && bundle exec rspec spec/custom`
- [ ] Rubocop：`eval "$(rbenv init -)" && bundle exec rubocop -a custom/`
- [ ] 前端 lint：`pnpm eslint app/javascript/dashboard/routes/dashboard/captain`
- [ ] 確認 `enterprise/` 在生產建置仍被剝離（既有部署決策，不在本計畫變更範圍）。

---

## Self-Review 對照

- **Spec coverage**：助理管理→Task 1/3；文件 RAG→Task 4/5/6/7；自動回覆/轉真人→Task 8；FAQ 學習+審核→Task 9；Playground→Task 10；前端沿用+解閘門+改名+隱藏第二期→Task 11；custom/ 接線→Task 0。授權防線、命名、OpenAI、失敗響亮→Global Constraints，各 Task 遵循。
- **命名一致**：全程 `Custom::Concierge::*` 與 `custom_concierge_*`；`concierge_assistant`（Inbox 關聯）、`ResponseBuilderService#generate` 回傳 `{reply, handoff, handoff_summary}` 在 Task 7/8/10 一致；`RetrievalService#top_matches`、`LlmClient#embed/#chat` 跨 Task 一致。
- **契約來源**：所有前端相容處以 MIT 前端（api client / store / 元件）實際讀取的欄位為權威；enterprise 可參考但不逐字搬用，程式與 jbuilder 獨立重寫，符合授權防線。
- **待確認的核心慣例**（實作時以 grep 驗證，非 placeholder）：`prepend_mod_with` 簽章、listener 註冊機制、`bot_handoff!` 存在、`Account`/`Inbox` 的 `include_mod_with` 呼叫、`installationTypes` 常數名。這些都在對應 Step 內附了查證指令與 fallback。
