export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const json = (data, status = 200) => new Response(JSON.stringify(data), {
      status, headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" }
    });

    if (url.pathname === "/health" && request.method === "GET") {
      return json({ ok: true, project: "Si Lếc", sharedKeyStore: Boolean(env.TBL_ADMIN) });
    }

    if (url.pathname === "/api/verify" && request.method === "POST") {
      if (!env.TBL_ADMIN) return json({ ok: false, message: "Máy chủ chưa kết nối kho KEY dùng chung." }, 503);
      const body = await request.json().catch(() => ({}));
      const key = String(body.key || "").trim();
      const deviceId = String(body.deviceId || "").trim();

      if (!key || key.length > 200) return json({ ok: false, message: "Vui lòng nhập mã KEY hợp lệ." }, 400);
      if (!/^[a-f0-9]{48,128}$/i.test(deviceId)) {
        return json({ ok: false, message: "Không nhận diện được thiết bị. Vui lòng tải lại trang." }, 400);
      }

      const raw = await env.TBL_ADMIN.get("key:" + key);
      if (!raw) return json({ ok: false, message: "KEY không hợp lệ." }, 401);

      let item;
      try { item = JSON.parse(raw); }
      catch { return json({ ok: false, message: "Dữ liệu KEY bị lỗi. Vui lòng liên hệ quản trị viên." }, 500); }

      if (item.revoked) return json({ ok: false, message: "KEY đã bị thu hồi." }, 401);
      if (item.deviceId && item.deviceId !== deviceId) {
        return json({ ok: false, message: "KEY này đã được kích hoạt trên một thiết bị khác." }, 403);
      }

      const now = Date.now();
      if (!item.activatedAt) {
        if (item.deviceId) {
          item.activatedAt = item.createdAt || now;
        } else {
          if (!Number.isFinite(Number(item.durationMs))) {
            if (!Number.isFinite(Number(item.durationDays))) {
              item.durationDays = item.expiresAt && item.createdAt
                ? Math.max(0, (item.expiresAt - item.createdAt) / 86400000) : 0;
            }
            item.durationMs = Math.max(0, Number(item.durationDays) || 0) * 86400000;
          }
          item.activatedAt = now;
          item.expiresAt = Number(item.durationMs) > 0 ? now + Number(item.durationMs) : null;
        }
      }

      if (item.expiresAt && now > Number(item.expiresAt)) {
        return json({ ok: false, message: "KEY đã hết hạn." }, 401);
      }

      if (!item.deviceId) item.deviceId = deviceId;
      await env.TBL_ADMIN.put("key:" + key, JSON.stringify(item));
      if (item.id) await env.TBL_ADMIN.put("id:" + item.id, JSON.stringify({ ...item, key }));

      return json({
        ok: true,
        message: item.user ? "Xác thực thành công. Xin chào " + item.user + "!" : "Xác thực KEY thành công.",
        user: item.user || null,
        activatedAt: item.activatedAt || null,
        expiresAt: item.expiresAt ? Number(item.expiresAt) : null,
        unlimited: !item.expiresAt,
        serverTime: now
      });
    }

    if (url.pathname === "/" && request.method === "GET" && env.ASSETS) {
      return env.ASSETS.fetch(request);
    }
    return new Response("Not found", { status: 404 });
  }
};