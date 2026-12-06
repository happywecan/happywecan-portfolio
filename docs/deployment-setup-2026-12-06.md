# 新帳號部署設定紀錄

日期：2026-12-06。目標：Next.js 前端獨立部署，Spring Boot API 放在新 GCP VM；使用 GitHub Actions，不建立 Jenkins 服務。此文件只記錄操作與非敏感設定，不保存密碼或 `.env`。

## 目前拓樸

- 前端：Vercel 帳號 `yahoo1438@gmail.com`（使用者名稱 `yahoo1438-4789`）、專案 `angelo-portfolio`，Framework 為 Next.js、Root Directory 為 `frontend/`。已把已提交的前端版本部署到 Vercel production；`https://angelo.happywecan.com/` 和 Vercel 預設網址均公開回傳 200，TLS 驗證通過。GitHub 倉庫尚未連接。
- API：GCP 專案 `angelo-portfolio-2026-1206`、`us-central1-a` 的 `angelo-portfolio-vm`；Spring Boot 與 Nginx 已在 VM 運行。`https://api.happywecan.com/api/portfolio` 已經過 Cloudflare 對外回傳 200，客戶端 TLS 驗證通過。
- 正式資料：MongoDB Atlas。使用者表示正式叢集「應該是 M0」；仍需在 Atlas 後台核對實際層級及連線設定。不得把本機 Mac mini 測試用 `.env` 複製到 VM。
- 日常部署目標：一次推送 `main`，Vercel 自動部署前端，GitHub Actions 部署 API。API workflow 目前只有手動觸發，待第一次端到端驗證後再考慮開啟 push 觸發。

## 已完成

1. 確認 gcloud 使用 `yahoo1438@gmail.com` 與新專案；新專案中原本沒有 VM。
2. 新專案已有 `us-central1` Docker Artifact Registry `happywecan`。
3. 啟用 IAM、IAM Credentials 與 Security Token Service API；建立 `github-actions` Workload Identity Pool、`github-main` OIDC provider 和 `github-portfolio-deploy` service account。Provider 限定 GitHub `happywecan/happywecan-portfolio` 的 `main` 分支。設定並確認 GitHub repository variables `GCP_WORKLOAD_IDENTITY_PROVIDER`、`GCP_DEPLOY_SERVICE_ACCOUNT`。未產生 service account key。
4. 將 Artifact Registry `happywecan` 的 writer 權限授予部署帳號、reader 權限授予 VM 專用帳號 `portfolio-vm`。部署帳號另取得 Compute Viewer、OS Admin Login、IAP Tunnel 與該 VM service account 的 Service Account User 權限；個人新 Google 帳號取得 OS Admin Login 與 IAP Tunnel 權限。
5. 建立獨立 `portfolio-vpc` 與 `portfolio-us-central1` 子網。`portfolio-iap-ssh` 只允許 Google IAP `35.235.240.0/20` 連線 22 port；`portfolio-cloudflare-http` 只允許 Cloudflare 公布的 IPv4 範圍連線 80 port。首次建立 Cloudflare 規則因 PowerShell 逗號傳參失敗，改用引號後成功。上線前應重新比對 [Cloudflare IPv4 清單](https://www.cloudflare.com/ips-v4)。
6. 建立 `e2-micro`、30 GB `pd-standard`、Ubuntu 24.04 VM `angelo-portfolio-vm`，啟用 OS Login，使用獨立 VM service account。啟動腳本 [bootstrap-api-vm.sh](../scripts/bootstrap-api-vm.sh) 安裝 Docker Compose 並建立 `/opt/portfolio`。IAP SSH 已能連線；啟動腳本最後 `Result=success`、`ExecMainStatus=0`，Docker service 為 `active`，Docker Compose 為 v5.8.1。空機 `free -h` 顯示約 953 MiB 總 RAM、532 MiB available；根磁碟 29 GB 中約 25 GB 可用。這只是空機基線，尚未證明 API 可穩定運行。
7. 將 VM 公開 IPv4 `34.68.158.225` 升為固定 IP `portfolio-api-ip`。此 IP 已附掛 VM，開始產生公開 IPv4 用量費；GCP 預算警報是通知，不是硬性支出上限。
8. AGY 審核非敏感部署檔副本，指出 Cloudflare 後方限流的真實 IP 問題；Codex 審核後把 Cloudflare IPv4 信任範圍與 `CF-Connecting-IP` 設定套用到 Nginx。把設定暫時複製到 VM，以正式使用的 `nginx:1.27-alpine` 映像執行 `nginx -t`，結果成功，隨後刪除暫存設定。AGY 的 CRLF 建議經 `.gitattributes` 核對後未套用；詳見 [AGY 交接紀錄](agy-rebuild-handoff.md)。
9. 使用者完成 Vercel 裝置授權後，`vercel whoami` 回報 `yahoo1438-4789`，Vercel API 的使用者信箱核對為 `yahoo1438@gmail.com`，帳號方案為 `hobby`。該帳號原本沒有專案；建立空的 `angelo-portfolio` 專案（ID `prj_VAo6ACVeVYHvxaTT4EqCaXNKBdGS`），設定 Framework `nextjs`、Root Directory `frontend`，將本機 `frontend/` 連到專案。CLI 自動把短期 `VERCEL_OIDC_TOKEN` 加到已忽略的本機 `.env.local`，保留既有的本機 `NEXT_PUBLIC_API_URL`。CLI 重複加上的 `.gitignore` 忽略規則已清理，沒有修改其他前端程式。Vercel Production 環境已設定 `NEXT_PUBLIC_API_URL` 與 `INTERNAL_API_URL` 為 `https://api.happywecan.com`；驗證兩個變數名稱存在、專案未連 Git。
10. 嘗試讀取 Atlas 後台時，瀏覽器連線主機回報不可用；因此尚未核對 Atlas 層級、資料或 Network Access。已請使用者在 Atlas 頁面確認叢集名稱、方案及是否允許新 VM 的固定 IP；不要求在聊天中提供連線 URI 或密碼。
11. 將正式 Atlas 叢集依使用者指示暫按 M0 免費方案估算，實際層級仍未由後台核對。AGY 在不接觸任何憑證的副本中起草 [正式環境檔安裝腳本](../scripts/install-production-env.ps1)。Codex 審查後要求把上傳暫存位置改為 VM 上權限 `0700` 的獨立目錄，套用後再把失敗清理改為刪除指定檔案與空目錄。PowerShell 語法解析通過；腳本尚未拿真實 `.env` 或 VM 執行。
12. 使用者回報已在 Atlas Network Access 加入 `34.68.158.225/32`；由於瀏覽器連線主機不可用，此為使用者回報，連線仍待實測。專案根目錄已建立 Git 忽略的 `.env.production.local` 本機模板；`git check-ignore` 確認套用 `.gitignore` 的 `.env.*` 規則。模板的 `SECRET_KEY` 已在本機產生 32-byte 隨機值，不在工具輸出或紀錄中顯示。Atlas URI 與管理員帳密仍待使用者在本機填入；沒有上傳 VM。
13. 使用者提供 Atlas URI（含資料庫使用者密碼）於聊天；紀錄不包含其值，正式上線前須輪替該密碼。使用者也已在本機忽略的 `.env.production.local` 填入必要值。對指定 Atlas 主機執行唯讀 `ping` 成功；URI 原本沒有資料庫路徑。只讀取資料庫與集合名稱後，`my_website` 與目前後端集合對應，故把本機 URI 的資料庫路徑設為 `my_website`，再以該 URI `ping` 成功。沒有讀取任何文件資料、沒有把憑證上傳 VM。AGY 上傳腳本第一次 `-ValidateOnly` 因 PowerShell 對 Git 預期的 stderr 處理而提前停止；Codex 修正後本機驗證通過。仍須先換 Atlas 資料庫使用者密碼並更新本機 URI，再重新驗證及上傳。

## 正式 Atlas 設定（使用者操作）

1. 到 Atlas 的 **Security → Network Access**，只加入新 VM 的固定 IPv4：`34.68.158.225/32`。不要以 `0.0.0.0/0` 開放所有來源。使用者已回報完成；VM 端唯讀 `ping` 與 API 資料讀取已驗證成功。
2. 在 Atlas **Database → Connect → Drivers** 取得正式叢集 URI，選擇現有正式資料庫名稱；不要使用 Mac mini 的 `app_test`。在專案根目錄已有本機 `.env.production.local`，其中 `SECRET_KEY` 已安全產生；使用者只需填入 `MONGODB_URI`、`ADMIN_USER`、`ADMIN_PASSWORD`。需要郵件功能時另填 `MAIL_USERNAME`、`MAIL_PASSWORD`。不在聊天、Issue 或文件中貼出值；此檔已被根目錄 `.gitignore` 的 `.env.*` 規則忽略。
3. 已在專案根目錄執行 `powershell -File scripts/install-production-env.ps1`。腳本拒絕被 Git 追蹤、未被忽略、明顯指向測試庫或不在 `mongodb.net` 的 MongoDB URI；通過後經 IAP 上傳到 VM `/opt/portfolio/.env`。已獨立驗證 `root:root`、`0600` 與暫存目錄清除，沒有輸出憑證。

## 首次 API 部署與驗證

1. 使用者明確選擇沿用目前 Atlas 資料庫使用者密碼。正式設定檔從本機已忽略的 `.env.production.local` 經 IAP 傳到 VM，安裝為 `/opt/portfolio/.env`、`root:root`、`0600`；暫存目錄已刪除。密碼曾出現在聊天，後續仍建議輪替，但不把內容寫入紀錄。
2. 本機建置後端映像並推送至新專案的私人 Artifact Registry，標籤為 `initial-20261206`。部署檔已複製到 VM。首次腳本因 Windows 複製產生 CRLF 而無法執行；在 VM 正規化換行後重試。
3. 原 Compose 健康檢查的 Actuator readiness 回傳 `DOWN`，使 Nginx 無法啟動。VM 端 Atlas DNS、TCP、唯讀 `ping` 和 `buildInfo` 均成功，Spring 的唯讀 `/api/portfolio` 亦回傳 200；Actuator 原因尚未確認。自動審核拒絕傳回可能含憑證的完整日誌，也拒絕暫時開放健康詳細資訊；這兩項操作均未執行。
4. Compose 與 GitHub Actions 驗證改用會實際讀取資料庫的 `/api/portfolio`。重啟後後端健康、Nginx 運行；經 Nginx 以正式 Host 與 HTTPS 轉送標頭測試回傳 200。當時 VM 可用記憶體 316 MiB，後端容器 228.4 MiB、Nginx 5.77 MiB。診斷用的檔案和 Python 映像已清理；沒有改動正式健康詳細資訊設定。

## 待完成與驗證

Vercel 前端：首次從 `frontend` 子目錄部署因 Root Directory 重複而失敗，改從乾淨工作樹根目錄部署成功。預覽驗證時 `vercel curl` 自動建立持續有效的 Protection Bypass for Automation 密鑰；因自動審核拒絕讀取該密鑰，已請使用者在 Vercel 專案 Deployment Protection 頁面刪除此密鑰，仍待確認。正式版 deployment ID `dpl_ByaH4i7bxya72Kc3erPL8LzKJpdK`；公開 `vercel.app` 網址回傳 200。使用者已把舊的 `angelo` A 紀錄換成 Vercel 指定的僅 DNS CNAME `e15c348d4b60b4b3.vercel-dns-017.com`；公開 DNS 與 Vercel 均確認紀錄正確、網域所有權已驗證。Vercel 憑證後來完成簽發，客製網域 `https://angelo.happywecan.com/` 回傳 200，TLS 驗證代碼 0；正式 API 的 CORS 預檢也允許此來源。此次部署使用已提交版本，不包含兩個尚未提交的前端版面修改。暫存工作樹已清理。

Cloudflare DNS 盤點：`api`、`angelo` 目前仍指向舊 IP `136.113.215.22`；根網域與 `www` 指向 Render；`noledge`、`rag` 是獨立 Tunnel。MX、SPF、DKIM 與 Google 驗證紀錄不屬於本次 API／前端切換，先保留。此盤點未刪除或改動 DNS。

API HTTPS：Cloudflare Origin CA 憑證已由使用者以 VM CSR 簽發，VM 上核對網域、私鑰、公鑰、效期與官方 Origin CA 根憑證均通過。憑證在 `/opt/portfolio/tls/api.crt`（root `0644`），私鑰留在 `/opt/portfolio/tls/api.key`（root `0600`）。Nginx／Compose 已部署監聽 443；防火牆 `portfolio-cloudflare-https` 只允許 Cloudflare IPv4 來源進入。VM 本機以正式主機名稱和 Cloudflare 根憑證進行 HTTPS 請求，HTTP 200、TLS 驗證代碼 0。憑證到期日為 2041-12-02 08:45 UTC，須自行追蹤。使用者回報已把 Cloudflare 全站模式從 Flexible 改為 Full (strict)，並把代理中的 `api` A 紀錄改到新 VM；外部 `https://api.happywecan.com/api/portfolio` 經 Cloudflare 回傳 HTTP 200，客戶端 TLS 驗證代碼 0。Cloudflare 控制台設定仍以使用者回報為準。

1. Atlas 費用先依使用者指定的 M0 免費假設估算，層級仍待在 Atlas 後台核對。正式連線及 VM 設定已驗證；仍須確認舊服務的上傳圖片來源與遷移方式，並在方便時輪替曾出現在聊天中的資料庫使用者密碼。
2. Vercel 正式版、客製網域與 API 均已對外回傳 200，前端網域的 TLS 與 API CORS 已驗證。仍須檢查網站各頁內容、圖片來源與後台流程；GitHub 倉庫連接及自動部署仍待完成。
3. 審核並推送部署檔，再手動執行一次 GitHub Actions workflow，驗證無金鑰自動部署。API 的手動初次部署已通過，但 Actuator readiness 仍顯示 `DOWN`；目前以實際資料讀取端點作容器健康檢查。外部 API 與前端驗證通過後，再評估開啟 push 自動部署。
4. 本機 `frontend` 的 `npm run build` 已通過（Next.js 16.2.6 編譯、TypeScript 與頁面產生），`backend-java` 的 `mvnw.cmd -q test` 也以 exit code 0 結束；測試中 MongoDB localhost 連線拒絕的背景日誌沒有造成測試失敗。VM Compose config、部署 YAML 解析、兩個 shell 腳本語法及 Nginx `nginx -t` 檢查已通過；GitHub Actions 實際執行仍待部署檔推送。

## 回復路徑

DNS 未切換前，新 VM 不接正式網站流量。若 API 無法穩定運行，保持舊網域設定；可停止 VM 減少 Compute 用量，但固定 IPv4 仍可能持續計費。若要完全移除此方案，先確認資料與上傳圖片備份，再刪除 VM、固定 IP、相關防火牆與 VPC、部署用 IAM 綁定及 GitHub repository variables；不要刪除舊專案或現有 Atlas 資料。
