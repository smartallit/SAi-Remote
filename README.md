# SAiDesk-Remote Support (web console)

Branded admin console for the SAiDesk-Remote / SM-Support RustDesk server of
Smart All Integration Technology Co., Ltd.

| Part | Source | Change |
|---|---|---|
| API + console backend | lejianwen/rustdesk-api @ c5687e1 | `api/rustdesk-api-saidesk.patch` (devices, passwords, 2FA), `go build -ldflags "-s -w" ./cmd/apimain.go` |
| Console frontend | lejianwen/rustdesk-api-web @ 3998c2a | `web/rustdesk-api-web-saidesk.patch`: branding, Thai, dashboard, blocked-ID page, client URI schemes |
| hbbs | rustdesk/rustdesk-server 1.1.16 | `hbbs/hbbs-1.1.16-id-blocker.patch`: `id-blocker (idb)` admin command; blocked IDs cannot register or be connected to |

Built package: release `saidesk-support-v1`. Install with `deploy/install.sh` (see deploy/README.md).
