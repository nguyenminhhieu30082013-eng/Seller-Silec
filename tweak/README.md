# Si Lếc KEY dylib

Target bundle identifier: `com.apple.mobile.silecbanfile`.

The tweak verifies keys against the existing Seller-Silec Worker endpoint using the existing API contract:

```http
POST /api/verify
Content-Type: application/json

{"key":"...","deviceId":"..."}
```

## Build

Open **Actions → Build Si Lếc Dylib → Run workflow** and enter the deployed Cloudflare Worker base URL (HTTPS, without the `/api/verify` suffix). Download the `Si-Lec-Dylib` artifact after the workflow succeeds.

The generated dylib is an injection component; it is not a standalone iOS app. Loading it requires a compatible tweak/injection environment and signing setup.
