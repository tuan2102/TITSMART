-- ==============================================================================
-- MIGRATION: BẬT RLS CHO BẢNG CÔNG TY / PHÒNG BAN + CỘT companies.internal_categories
-- ------------------------------------------------------------------------------
-- Các bảng dưới đây được tạo mà chưa bật Row Level Security, nên bất kỳ ai có
-- publishable/anon key (nằm sẵn trong app) cũng đọc/sửa/xóa được. Từ đây chỉ tài
-- khoản đã đăng nhập mới truy cập được, giống các bảng nghiệp vụ khác.
-- App chỉ đọc các bảng này sau khi đăng nhập (cần companyId của người dùng).
-- ==============================================================================

-- App đọc/ghi cột này (apiSupabase.ts: thông tin thương hiệu công ty) nhưng chưa migration nào tạo.
ALTER TABLE public.companies ADD COLUMN IF NOT EXISTS internal_categories JSONB DEFAULT '{}'::jsonb;

ALTER TABLE public.companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.company_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.modules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.company_modules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.company_branding ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.company_project_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.company_task_statuses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.company_expense_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.company_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.department_transfer_history ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authenticated Full Access" ON public.companies;
CREATE POLICY "Authenticated Full Access" ON public.companies FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.company_users;
CREATE POLICY "Authenticated Full Access" ON public.company_users FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.modules;
CREATE POLICY "Authenticated Full Access" ON public.modules FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.company_modules;
CREATE POLICY "Authenticated Full Access" ON public.company_modules FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.company_branding;
CREATE POLICY "Authenticated Full Access" ON public.company_branding FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.company_project_categories;
CREATE POLICY "Authenticated Full Access" ON public.company_project_categories FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.company_task_statuses;
CREATE POLICY "Authenticated Full Access" ON public.company_task_statuses FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.company_expense_categories;
CREATE POLICY "Authenticated Full Access" ON public.company_expense_categories FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.company_settings;
CREATE POLICY "Authenticated Full Access" ON public.company_settings FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.departments;
CREATE POLICY "Authenticated Full Access" ON public.departments FOR ALL TO authenticated USING (true) WITH CHECK (true);
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.department_transfer_history;
CREATE POLICY "Authenticated Full Access" ON public.department_transfer_history FOR ALL TO authenticated USING (true) WITH CHECK (true);

NOTIFY pgrst, 'reload schema';
