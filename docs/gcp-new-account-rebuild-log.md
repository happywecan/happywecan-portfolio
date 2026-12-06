# GCP 新帳號重建紀錄與操作教學

更新日期：2026-12-06（Asia/Taipei）

目標：用新的 Google 帳號重新建立 Angelo Portfolio 的部署流程。每完成一個步驟，就在此文件記錄實際結果、驗證與下一步。不要把密碼、OAuth 授權碼、API key、`.env` 內容或服務帳號金鑰寫入此文件。

## 目前進度

| 步驟 | 狀態 | 已驗證結果 |
| --- | --- | --- |
| 1. 確認舊專案停止計費服務 | 完成 | `focal-freedom-473403-f8` 的 `billingEnabled` 為 `false`，`billingAccountName` 為空；專案生命週期仍是 `ACTIVE`。Billing 停用後，Google 會停止該專案需計費的服務。因 API 拒絕查詢，資源是否仍存在無法確認。 |
| 2. 建立獨立的本機 gcloud 設定 | 完成 | 已建立並啟用 `new-portfolio`；原本的 `default` 設定仍保留舊帳號及舊專案。 |
| 3. 登入新帳號 | 完成 | `gcloud auth login` 回報登入 `yahoo1438@gmail.com`，`new-portfolio` 尚未選專案。 |
| 4. 盤點新帳號現有資源 | 完成 | 可見既有專案 `angelo-gcp-vm`，其 Billing 停用、綁定的舊帳單帳戶為 `018719-044F04-22E103`，Compute Engine API 未啟用。可見開啟中的帳單帳戶 `01F2F4-06B895-940CE2`。尚未確認 AI Pro 每月額度是否已套用此帳單帳戶。 |
| 5. 決定沿用既有專案或建立新專案 | 完成 | 依照「在另一個帳號重新建立一次流程」的需求，建立全新專案；既有 `angelo-gcp-vm` 保持 Billing 停用。 |
| 6. 確認 AI Pro 額度及帳單綁定 | 完成 | 使用者提供 GCP Credits 頁面資料：6 筆 `Google Developer Program premium benefit - CREDIT_TYPE_MONTHLY`，每筆 NT$325、100% 可使用，適用 Google Cloud Platform 與 Google Maps API；頁面選取的帳單帳戶為 `01F2F4-06B895-940CE2`。 |
| 7. 建立基礎設施與部署 | 進行中 | 新專案 `angelo-portfolio-2026-1206` 已連結帳單帳戶 `01F2F4-06B895-940CE2`，設有專案及帳戶預算警報。已建立 Artifact Registry、GitHub OIDC 身分、獨立 VPC，以及 `us-central1-a` 的 e2-micro VM `angelo-portfolio-vm`；Docker 已安裝。正式 Atlas、Vercel 帳號、部署驗證及 DNS 切換未完成。詳見 [部署設定紀錄](deployment-setup-2026-12-06.md)。 |
| 8. 驗證並切換正式流量 | 待執行 | 驗證網站、API、登入、CMS、上傳圖片、郵件、備份與每月費用後再切 DNS。 |

## 已執行步驟

### 1. 確認舊專案

```powershell
gcloud billing projects describe focal-freedom-473403-f8 --format='json(projectId,billingAccountName,billingEnabled)'
gcloud projects describe focal-freedom-473403-f8 --format='json(projectId,lifecycleState,name)'
```

結果：Billing 停用，專案仍為 `ACTIVE`。`compute instances describe` 因 Billing 停用被拒絕，不能把這個錯誤解讀為 VM 已刪除。停用前的用量仍可能延遲入帳。

### 2. 建立新的本機設定並登入

```powershell
gcloud config configurations create new-portfolio --activate
gcloud auth login
gcloud config configurations list
```

結果：新設定登入 `yahoo1438@gmail.com`，舊 `default` 設定未被覆蓋。此時新設定沒有預設專案，這是正常的。

查詢目前設定：

```powershell
gcloud config configurations list
gcloud config get-value account
gcloud config get-value project
```

日後如需切換設定：

```powershell
gcloud config configurations activate new-portfolio
gcloud config configurations activate default
```

### 3. 盤點新帳號

```powershell
gcloud projects list
gcloud billing accounts list
gcloud billing projects describe angelo-gcp-vm
```

結果：`angelo-gcp-vm` 已存在但 Billing 停用，Compute Engine API 未啟用；`01F2F4-06B895-940CE2` 是目前可見的開啟中帳單帳戶。帳單帳戶「可見」不等於 AI Pro 額度已套用。

## 接下來逐步操作

### 4. 確認額度套用位置

1. 用 `yahoo1438@gmail.com` 登入 [Google Developer Program My Benefits](https://developers.google.com/profile/benefits)。
2. 找到每月 US$10 Google Cloud credit，查看是否已領取、套用的帳單帳戶與「Always use this billing account」設定。
3. 到 [GCP Billing Credits](https://console.cloud.google.com/billing) 選帳單帳戶 `01F2F4-06B895-940CE2`，核對額度是否顯示為可用。
4. 僅記錄額度狀態、帳單帳戶 ID 和期限；不要記錄付款資料。

2026-12-06 使用者回報：Credits 頁面有 6 筆可使用的每月開發者抵免額，每筆 NT$325；最早一筆顯示的結束日期是 2027-03-10，其餘顯示至 2027 年不同日期。頁面所選 Billing account ID 是 `01F2F4-06B895-940CE2`，與 CLI 找到的開啟中帳單帳戶一致。未將抵免額 ID 抄入紀錄。

驗收：預計用於新專案的帳單帳戶確實收到 AI Pro 額度。

### 5. 選定專案並設定本機預設值

若建立全新專案，先決定全域唯一的 project ID，再建立並連結目標帳單帳戶。若沿用 `angelo-gcp-vm`，先檢查該專案是否有要保留的內容，再重新啟用 Billing。最後執行：

2026-12-06 實際操作：

```powershell
gcloud projects create angelo-portfolio-2026-1206 --name='Angelo Portfolio'
```

結果：專案 `angelo-portfolio-2026-1206` 建立成功、生命週期為 `ACTIVE`。建立時 `gcloud` 帳號為 `yahoo1438@gmail.com`。

接著實際執行：

```powershell
gcloud config set project angelo-portfolio-2026-1206
gcloud billing projects link angelo-portfolio-2026-1206 --billing-account=01F2F4-06B895-940CE2
gcloud billing projects describe angelo-portfolio-2026-1206
```

驗證：`billingEnabled: true`，`billingAccountName: billingAccounts/01F2F4-06B895-940CE2`；`new-portfolio` 的預設帳號與專案分別為 `yahoo1438@gmail.com` 與 `angelo-portfolio-2026-1206`。舊 `default` 設定及舊專案未變更。連結 Billing 本身未建立 VM 或其他運算資源。

### 費用提醒

2026-12-06：確認帳單幣別為 TWD；啟用新專案的 `billingbudgets.googleapis.com` 後，建立名為 `Angelo Portfolio gross monthly 300 TWD` 的月度預算。範圍只包含新專案，排除所有抵免額計算折抵前用量，提醒門檻為 50%、80%、100%。已用 `gcloud billing budgets list` 驗證預算存在。一般預算提醒不會自動停止服務。

2026-12-06：同一帳單帳戶還連結其他 GCP 專案，因此另建 `All GCP projects gross monthly 325 TWD` 帳單帳戶層級月度提醒，同樣排除抵免額、在 50%、80%、100% 發通知。已驗證兩個預算均存在。它們都是提醒，不是硬性支出上限。

```powershell
gcloud billing budgets create --billing-account=01F2F4-06B895-940CE2 --display-name='Angelo Portfolio gross monthly 300 TWD' --budget-amount=300TWD --calendar-period=month --filter-projects=projects/angelo-portfolio-2026-1206 --credit-types-treatment=exclude-all-credits --threshold-rule=percent=0.50 --threshold-rule=percent=0.80 --threshold-rule=percent=1.00
```

```powershell
gcloud config configurations activate new-portfolio
gcloud config set project <NEW_PROJECT_ID>
gcloud config list
gcloud billing projects describe <NEW_PROJECT_ID>
```

驗收：`account` 是新帳號，`project` 是目標專案，`billingEnabled` 為 `true`，帳單帳戶與額度套用位置一致。

### 6. 部署前的專案修改

目前 `.github/workflows/deploy-vm.yml`、`docker-compose.vm-pull.yml`、`scripts/deploy-vm-pull.sh` 和部署文件都含舊 project ID、舊映像路徑、舊 VM 或 Workload Identity 設定。新專案建好後要逐項更新並檢查 diff；不能直接讓現有 workflow 對新專案部署。正式 DNS 仍指向舊 IP，須等新服務驗證後再切換。

資料來源：使用者確認正式環境連接 MongoDB Atlas，測試環境連接 Mac mini 的 MongoDB。管理後台圖片原本存放在舊 VM 的 `static/uploads`。重建前需確認正式 Atlas 連線與圖檔可取得及有備份；Billing 停用後，舊 VM 磁碟不保證能恢復。

2026-12-06 盤點：本機 `.env` 有 MongoDB、郵件及 JWT 設定，但其三個 MongoDB URI 都不是 Atlas 位址。標示 production 的本機 URI 做唯讀 `ping` 失敗；不能假定它就是目前正式資料來源。沒有輸出或保存 URI、密碼。Repository 中追蹤了 `static/uploads` 的 2 張圖片；尚未確認舊 VM 上是否另有未同步的圖片。新 VM 的 `.env` 不能直接複製本機 `.env`，須先確認正確的正式資料庫與圖檔來源。

### 資料庫環境分流決定

| 執行環境 | 資料庫 | 設定方式 |
| --- | --- | --- |
| 正式 GCP VM | MongoDB Atlas 的正式資料庫 | 只在正式 VM 的私有 `.env` 設定正式 `MONGODB_URI`；不得帶入測試庫 URI。 |
| 測試／本機或 Mac mini | Mac mini 的測試 MongoDB | 只在測試環境的私有 `.env` 設定測試 `MONGODB_URI`；測試資料庫使用獨立 DB 名稱。 |

2026-12-06 用 `docker compose -f docker-compose.yml config --format json` 驗證目前本機 Compose 解析結果：後端的 `MONGODB_URI` 指向 Mac mini 的 Tailscale 位址 `100.120.13.3:27017`，資料庫 `app_test`。Docker Desktop daemon 當時未啟動，故這是「下次用目前設定啟動」的目的地，尚未驗證任何已執行容器的實際連線。未記錄 URI 中的帳密。

Java 後端目前的 `application.properties` 使用 `spring.mongodb.uri=${MONGODB_URI:...}`。程式沒有讀取 `DB_MODE`、`MONGODB_URL_PROD` 或 `MONGODB_URL_DEV`。因此不新增 `DB_MODE` 來切換資料庫；由每個環境各自提供單一 `MONGODB_URI`，並保留既有的 `ENVIRONMENT=production` 作為正式環境標記。未來若需要防呆，可另外加入啟動時檢查正式環境 URI 與 DB 名稱的驗證，而不是讓同一份 `.env` 同時保存正式與測試憑證。

2026-12-06：啟用並驗證新專案的 `compute.googleapis.com` 與 `artifactregistry.googleapis.com`。這只啟用 API，尚未建立 VM 或映像儲存庫。

2026-12-06：將部署設定副本交給 AGY 製作本機草案；Codex 比對其 diff 後，更新 `.github/workflows/deploy-vm.yml`、`docker-compose.vm-pull.yml`、`scripts/deploy-vm-pull.sh` 和 `gcp/cloudbuild-vm.yaml`。新專案 ID、`us-central1` 映像區域、`angelo-portfolio-vm` 名稱已寫入；GitHub Workload Identity 與部署服務帳號改成待設定的 repository variables。自動 `push` 部署暫停，保留手動 `workflow_dispatch`。Docker Compose config、YAML 解析、shell 語法和 diff 檢查通過。詳見 [AGY handoff](agy-rebuild-handoff.md)。

2026-12-06：確認新專案 `us-central1` 原本沒有 Artifact Registry 儲存庫，隨後建立 Docker 儲存庫 `happywecan`。用 `gcloud artifacts repositories describe` 驗證格式為 `DOCKER`，儲存庫大小為 0 MB。映像尚未推送。

## 零新增月費的部署預算（規劃，未保證）

- 正式站規劃使用 `us-central1` 的單一 `e2-micro` VM 與 30 GB standard persistent disk，前提是同一帳單帳戶未在其他專案用掉共享的 Compute Engine 免費額度。2026-12-06 唯讀檢查：同帳單的另一個可見專案 `gen-lang-client-0030769170` 未啟用 Compute Engine API，沒有看到它使用此額度的跡象。正式資料庫使用現有 Atlas；測試服務與測試資料庫留在 Mac mini。
- 公用 IPv4 按官方 US$0.005／小時計，30 天約 US$3.60（以 NT$32.5／US$ 示意約 NT$117）。這是主要的固定雲端費用，預計由已確認在帳單帳戶上的抵免額抵扣。Artifact Registry 超過免費的 0.5 GB 儲存、網路超過 VM 免費傳出額度、備份與 API 呼叫可能再產生成本。
- Google AI Pro 每月開發者抵免額約 US$10；使用者在相同帳單帳戶看到 6 筆 NT$325、全額可用的抵免額，且各筆到期日不同。不能把它們視為永久每月額度；按帳單實際抵扣及到期日追蹤。若只用單月 NT$325 估算，IPv4 約佔 NT$117，剩餘約 NT$208 供其他 GCP 用量與付費 API；實際數字會受匯率、流量、映像儲存和其他專案影響。
- 目前程式碼只有 `GEMINI_API_KEY` 範例設定，沒有實際 Gemini API 呼叫。新增 API 功能時先限制模型、請求速率與用量；若使用 Gemini API 的 Prepay 計費，可能須先建立正的預付餘額，才能使用 Google Cloud 抵免額，不能預設一定零現金支出。
- 正式站切換前核對 VM、Artifact Registry、Atlas、DNS、圖片備份及帳單報表；部署後第一週逐日看折抵前費用與抵免額用量，再決定是否增加 API 額度。

### e2-micro 容量判斷

2026-12-06 修正：使用者指出目前前後端同置 e2-micro 已超過記憶體容量。因此不再以「在 GitHub 建置、VM 只執行」作為可解決 RAM 的理由；外部建置只省建置時的記憶體，常駐容器仍會佔 RAM。新方案由 Vercel 託管個人作品集的 Next.js 前端；GCP e2-micro 僅執行 Spring Boot API 與 Nginx；正式資料庫使用 MongoDB Atlas，測試資料庫留在 Mac mini。Vercel Hobby 的適用條件及限額在上線前確認。這個拆分減少 VM 常駐記憶體，但 Spring Boot、Docker 與 Nginx 仍可能接近 1 GB；部署前應以既有測量值為基準，上線後驗證 `free -h`、`docker stats`、回應時間及 OOM 紀錄。若 API 單獨運行仍超標，不應依賴 swap 掩蓋問題，需再調整 JVM 記憶體或部署位置。

日常部署目標：完成 Vercel GitHub 連接、DNS、正式 Atlas 設定及第一次部署驗證後，推送 `main` 即讓 Vercel 更新前端、GitHub Actions 建置及部署 API。跨前後端的變更應保持 API 相容，避免兩邊部署完成時間不同造成短暫錯誤。目前新 VM、GCP Workload Identity 與 Vercel 空專案已建立，但 Atlas 與 GitHub 倉庫尚未接入，GitHub Actions 僅保留手動觸發；第一次部署驗證完成前不開啟 `push` 自動部署。未經使用者核准，不進行遠端發佈或推送。最新狀態見 [部署設定紀錄](deployment-setup-2026-12-06.md)。

來源：[GCP 免費額度](https://docs.cloud.google.com/free/docs/free-cloud-features)、[公用 IPv4 計價](https://cloud.google.com/vpc/pricing)、[Google Developer Program 額度規則](https://developers.google.com/profile/help/benefits)、[Gemini API Prepay 說明](https://developers.google.com/profile/help/faq)。

## 參考

- [Google：停用 Billing 對服務的影響](https://docs.cloud.google.com/billing/docs/how-to/modify-project)
- [Google Developer Program 額度規則](https://developers.google.com/profile/help/benefits)
- [專案現有 VM 部署文件](gcp-vm-deployment.md)
