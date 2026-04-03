## 漂流瓶 · 多人在线实时（网页）

一个独立的静态网页项目：扔漂流瓶（写信）、捞漂流瓶（随机陌生人）、打开瓶子读信、留言回复；使用 Supabase 存储与 Realtime 同步。

### 运行

- 直接双击打开 `index.html` 通常也能用，但推荐用本地静态服务器（避免浏览器模块加载限制）：

```bash
python3 -m http.server 5173
```

然后访问 `http://localhost:5173/`

### 配置 Supabase

1. 在 Supabase 新建项目
2. 在 SQL Editor 执行：`supabase/migrations/010_drift_bottles.sql`
3. Authentication → Providers：
   - 启用 **Anonymous**（推荐一键进海洋），或启用 **Email**
4. Database → Replication：
   - 确认 `drift_bottles`、`drift_bottle_comments` 已加入 `supabase_realtime`（迁移也会尝试自动加入）
5. 打开网页，点击右上角 **连接 Supabase**，填入：
   - Project URL
   - anon public key（**不要**使用 `service_role`）

