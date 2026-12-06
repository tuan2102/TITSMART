-- ==============================================================================
-- MIGRATION: CẤP QUYỀN CHO API (anon / authenticated / service_role) TRÊN SCHEMA public
-- ------------------------------------------------------------------------------
-- Project Supabase tạo mới không còn tự cấp quyền bảng cho các role của API như
-- project cũ, nên app nhận lỗi 42501 "permission denied for table ...".
-- Quyền ở đây chỉ là "cửa ngoài": RLS đã bật trên mọi bảng và chỉ có policy cho
-- authenticated, nên người chưa đăng nhập (anon) vẫn không đọc/ghi được dữ liệu.
-- ==============================================================================

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated, service_role;

-- Bảng tạo sau này (bởi postgres qua SQL Editor / migration) tự có quyền tương tự
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO anon, authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT ALL ON TABLES TO service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO anon, authenticated, service_role;

-- Hàm trợ giúp RLS (các hàm cấp quỹ đã tự GRANT riêng cho authenticated)
GRANT EXECUTE ON FUNCTION public.get_current_user_company_id() TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
