// Ghép toàn bộ supabase/migrations/*.sql (đúng thứ tự) thành 01_schema_full.sql để dán vào SQL Editor.
// Chạy lại sau mỗi lần thêm/sửa migration:  node database/new-project/build_schema_full.cjs
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const migDir = path.join(root, 'supabase', 'migrations');
const out = path.join(__dirname, '01_schema_full.sql');

const header = `-- =============================================================================
-- BƯỚC 1/2 - TẠO TOÀN BỘ BẢNG CHO PROJECT SUPABASE MỚI (DATABASE TRỐNG)
-- -----------------------------------------------------------------------------
-- Mở SQL Editor của project MỚI > New query > dán TOÀN BỘ file này > Run.
-- Kết quả đúng: "Success. No rows returned".
--
-- File đã tự bật RLS cho mọi bảng nên Supabase không hỏi về RLS nữa. Nếu vẫn hiện
-- hộp thoại "Row Level Security" thì bấm "Run without RLS" - KHÔNG bấm
-- "Run and enable RLS" (Supabase sẽ chèn thêm lệnh sai -> lỗi 42P01 v_user_id).
-- Nếu hỏi "destructive operation" thì bấm "Run this query" (chỉ là các lệnh
-- DROP POLICY IF EXISTS để tạo lại quyền, không xóa dữ liệu).
--
-- Kết quả: đủ bảng + công ty TITSMART + module + phòng "Chưa phân phòng",
-- KHÔNG có dự án / nhân viên / dữ liệu nào. Bước 2: chạy create_admin.sql.
-- Chạy lại nhiều lần vẫn an toàn; lỗi giữa chừng thì không có gì được tạo.
--
-- FILE TỰ SINH từ supabase/migrations/*.sql bằng build_schema_full.cjs - đừng sửa tay.
-- =============================================================================
`;

const parts = fs.readdirSync(migDir).filter(f => f.endsWith('.sql')).sort().map(f => {
  const body = fs.readFileSync(path.join(migDir, f), 'utf8').replace(/^﻿/, '');
  const bar = '-- ' + '#'.repeat(77);
  return `\n\n${bar}\n-- ${f}\n${bar}\n${body}\n;\n`;
});

fs.writeFileSync(out, header + parts.join(''), 'utf8');
console.log(`Đã ghi ${path.relative(root, out)} (${parts.length} migration)`);
