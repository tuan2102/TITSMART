BEGIN;
-- =============================================================================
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


-- #############################################################################
-- 20261101000000_base_schema.sql
-- #############################################################################
-- ==============================================================================
-- MIGRATION GỐC: TẠO TOÀN BỘ BẢNG NGHIỆP VỤ CỦA TITSMART
-- ------------------------------------------------------------------------------
-- Trước đây các bảng gốc (engineers, projects, tasks...) được tạo tay trên Supabase
-- cloud nên thư mục migrations không tự dựng được database mới. File này gom lại:
--   1. database/supabase-import/01_schema.sql   (khớp cột với dữ liệu export cloud)
--   2. database/fix_local_missing_columns.sql   (cột bổ sung + bảng attendance_logs)
--   3. Các cột các migration sau cần sẵn: engineers.auth_user_id, expenses.fund_request_id
-- Mọi lệnh đều IF NOT EXISTS nên chạy lại trên database đã có bảng vẫn an toàn.
-- ==============================================================================


CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- -----------------------------------------------------------------------------
-- engineers (Nhân sự & tài khoản)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.engineers (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.engineers
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS username TEXT,
  ADD COLUMN IF NOT EXISTS name TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS title TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS avatar TEXT,
  ADD COLUMN IF NOT EXISTS phone TEXT,
  ADD COLUMN IF NOT EXISTS email TEXT,
  ADD COLUMN IF NOT EXISTS role TEXT DEFAULT 'Kỹ sư',
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'Hoạt động',
  ADD COLUMN IF NOT EXISTS password TEXT,
  ADD COLUMN IF NOT EXISTS password_hash TEXT,
  ADD COLUMN IF NOT EXISTS is_locked BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS project_codes TEXT[] DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS permissions JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS engineers_username_key ON public.engineers (username);

-- -----------------------------------------------------------------------------
-- projects (Dự án)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.projects (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS code TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS name TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS client TEXT,
  ADD COLUMN IF NOT EXISTS location TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS contract_value NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS progress_percent NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS active_teams INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_tasks INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS completed_tasks INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS issue_tasks_count INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS manager_id UUID,
  ADD COLUMN IF NOT EXISTS manager_name TEXT,
  ADD COLUMN IF NOT EXISTS members JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS member_ids JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS start_date DATE,
  ADD COLUMN IF NOT EXISTS end_date DATE,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS diagram_url TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS projects_code_key ON public.projects (code);

-- -----------------------------------------------------------------------------
-- project_members (Thành viên dự án)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.project_members (
  project_id UUID REFERENCES public.projects(id) ON DELETE CASCADE,
  engineer_id UUID REFERENCES public.engineers(id) ON DELETE CASCADE,
  role TEXT,
  created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  PRIMARY KEY (project_id, engineer_id)
);

-- -----------------------------------------------------------------------------
-- tasks (Tiến độ & hạng mục công việc)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.tasks (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS stt TEXT,
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS name TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS project_name TEXT,
  ADD COLUMN IF NOT EXISTS volume NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS unit TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS progress NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'Chưa làm',
  ADD COLUMN IF NOT EXISTS priority TEXT DEFAULT 'Medium',
  ADD COLUMN IF NOT EXISTS purchase_status TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS constr_status TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS issue TEXT,
  ADD COLUMN IF NOT EXISTS issue_status TEXT,
  ADD COLUMN IF NOT EXISTS is_done BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS is_section_header BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS section_name TEXT,
  ADD COLUMN IF NOT EXISTS parent_id UUID,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS assigner_id UUID,
  ADD COLUMN IF NOT EXISTS assigner_name TEXT,
  ADD COLUMN IF NOT EXISTS assigned_engineer_id UUID,
  ADD COLUMN IF NOT EXISTS assigned_engineer_name TEXT,
  ADD COLUMN IF NOT EXISTS reviewer_id UUID,
  ADD COLUMN IF NOT EXISTS reviewer_name TEXT,
  ADD COLUMN IF NOT EXISTS due_date DATE,
  ADD COLUMN IF NOT EXISTS source_row JSONB DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- materials (Danh mục & kho vật tư)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.materials (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.materials
  ADD COLUMN IF NOT EXISTS stt TEXT,
  ADD COLUMN IF NOT EXISTS code TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS name TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS english_name TEXT,
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS project_name TEXT,
  ADD COLUMN IF NOT EXISTS volume NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS unit TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS unit_price NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS status TEXT,
  ADD COLUMN IF NOT EXISTS constr_status TEXT,
  ADD COLUMN IF NOT EXISTS supplier TEXT,
  ADD COLUMN IF NOT EXISTS initial_stock NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS current_stock NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_import NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_export NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS category TEXT,
  ADD COLUMN IF NOT EXISTS specs TEXT,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- inventory_transactions (Nhập / xuất kho)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.inventory_transactions (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.inventory_transactions
  ADD COLUMN IF NOT EXISTS "type" TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS "date" TIMESTAMPTZ NOT NULL,
  ADD COLUMN IF NOT EXISTS material_id UUID,
  ADD COLUMN IF NOT EXISTS material_code TEXT,
  ADD COLUMN IF NOT EXISTS material_name TEXT,
  ADD COLUMN IF NOT EXISTS specs TEXT,
  ADD COLUMN IF NOT EXISTS category TEXT,
  ADD COLUMN IF NOT EXISTS unit TEXT,
  ADD COLUMN IF NOT EXISTS quantity NUMERIC NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS source_or_project TEXT,
  ADD COLUMN IF NOT EXISTS receiver_name TEXT,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- issues + issue_timeline_logs (Sự cố) - CSV hiện không có dữ liệu
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.issues (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.issues
  ADD COLUMN IF NOT EXISTS incident_code TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS title TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS project_name TEXT,
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS location TEXT,
  ADD COLUMN IF NOT EXISTS reported_by TEXT,
  ADD COLUMN IF NOT EXISTS reported_time TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS description TEXT,
  ADD COLUMN IF NOT EXISTS photo_url TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'OPEN',
  ADD COLUMN IF NOT EXISTS priority TEXT DEFAULT 'STANDARD',
  ADD COLUMN IF NOT EXISTS assigned_to TEXT,
  ADD COLUMN IF NOT EXISTS manager_directives TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

CREATE TABLE IF NOT EXISTS public.issue_timeline_logs (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.issue_timeline_logs
  ADD COLUMN IF NOT EXISTS issue_id UUID,
  ADD COLUMN IF NOT EXISTS "time" TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS author TEXT,
  ADD COLUMN IF NOT EXISTS message TEXT;

-- -----------------------------------------------------------------------------
-- material_plans (Kế hoạch vật tư & kỹ thuật)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.material_plans (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.material_plans
  ADD COLUMN IF NOT EXISTS parent_id UUID,
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS stt TEXT,
  ADD COLUMN IF NOT EXISTS job_content TEXT,
  ADD COLUMN IF NOT EXISTS unit TEXT,
  ADD COLUMN IF NOT EXISTS contract_volume NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS technical_standards TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT,
  ADD COLUMN IF NOT EXISTS progress TEXT,
  ADD COLUMN IF NOT EXISTS progress_status TEXT,
  ADD COLUMN IF NOT EXISTS tech_spec_model TEXT,
  ADD COLUMN IF NOT EXISTS tech_spec_origin TEXT,
  ADD COLUMN IF NOT EXISTS tech_spec_status TEXT,
  ADD COLUMN IF NOT EXISTS ordered_volume NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS ordered_status TEXT,
  ADD COLUMN IF NOT EXISTS expected_date DATE,
  ADD COLUMN IF NOT EXISTS issue_content TEXT,
  ADD COLUMN IF NOT EXISTS issue_status TEXT,
  ADD COLUMN IF NOT EXISTS doc_co BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS doc_cq BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS doc_fire_inspection BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS doc_stamp BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS dispatch_to_site BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS dispatch_date DATE,
  ADD COLUMN IF NOT EXISTS supply_scope TEXT,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- purchasing_plans (Kế hoạch mua hàng & tài chính)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.purchasing_plans (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.purchasing_plans
  ADD COLUMN IF NOT EXISTS material_plan_id UUID,
  ADD COLUMN IF NOT EXISTS parent_id UUID,
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS stt TEXT,
  ADD COLUMN IF NOT EXISTS content TEXT,
  ADD COLUMN IF NOT EXISTS job_content TEXT,
  ADD COLUMN IF NOT EXISTS unit TEXT,
  ADD COLUMN IF NOT EXISTS contract_volume NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS contractor_volume NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS volume_contract NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS volume_order NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS unit_price NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS vat_rate NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS vat_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS prepay_percent NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS prepay_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS remaining_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS supplier_quote NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS selected_supplier TEXT,
  ADD COLUMN IF NOT EXISTS order_status TEXT,
  ADD COLUMN IF NOT EXISTS contract_status TEXT,
  ADD COLUMN IF NOT EXISTS invoice_status TEXT,
  ADD COLUMN IF NOT EXISTS payment_date DATE,
  ADD COLUMN IF NOT EXISTS expected_delivery_date DATE,
  ADD COLUMN IF NOT EXISTS actual_delivery_date DATE,
  ADD COLUMN IF NOT EXISTS issues TEXT,
  ADD COLUMN IF NOT EXISTS resolution TEXT,
  ADD COLUMN IF NOT EXISTS resolved BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- expenses (Chi phí dự án / văn phòng)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.expenses (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.expenses
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS "date" DATE,
  ADD COLUMN IF NOT EXISTS stt TEXT,
  ADD COLUMN IF NOT EXISTS content TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS description TEXT,
  ADD COLUMN IF NOT EXISTS unit TEXT,
  ADD COLUMN IF NOT EXISTS quantity NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS unit_price NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS tax_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS income_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS balance_fund NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS category TEXT,
  ADD COLUMN IF NOT EXISTS payment_method TEXT,
  ADD COLUMN IF NOT EXISTS requester TEXT,
  ADD COLUMN IF NOT EXISTS spender_name TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT,
  ADD COLUMN IF NOT EXISTS invoice_url TEXT,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- labor_payrolls (Lương công nhật) - CSV hiện không có dữ liệu
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.labor_payrolls (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.labor_payrolls
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS worker_name TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS role TEXT,
  ADD COLUMN IF NOT EXISTS working_days NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS daily_rate NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_salary NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS advance_payment NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS remaining_payment NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS payment_status TEXT,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- document_tracks (Theo dõi hồ sơ & hợp đồng)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.document_tracks (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.document_tracks
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS project_id TEXT,
  ADD COLUMN IF NOT EXISTS stt TEXT,
  ADD COLUMN IF NOT EXISTS document_type TEXT,
  ADD COLUMN IF NOT EXISTS doc_type TEXT,
  ADD COLUMN IF NOT EXISTS contract_no TEXT,
  ADD COLUMN IF NOT EXISTS contract_name TEXT,
  ADD COLUMN IF NOT EXISTS company TEXT,
  ADD COLUMN IF NOT EXISTS receiver_name TEXT,
  ADD COLUMN IF NOT EXISTS phone TEXT,
  ADD COLUMN IF NOT EXISTS address TEXT,
  ADD COLUMN IF NOT EXISTS send_date DATE,
  ADD COLUMN IF NOT EXISTS receive_date DATE,
  ADD COLUMN IF NOT EXISTS due_date DATE,
  ADD COLUMN IF NOT EXISTS remind_days INTEGER,
  ADD COLUMN IF NOT EXISTS doc_status TEXT,
  ADD COLUMN IF NOT EXISTS side TEXT,
  ADD COLUMN IF NOT EXISTS contract_value NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS prepay_percent NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS prepay_amount NUMERIC DEFAULT 0,
  ADD COLUMN IF NOT EXISTS payment_status TEXT,
  ADD COLUMN IF NOT EXISTS is_completed BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS file_urls JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS submission_date DATE,
  ADD COLUMN IF NOT EXISTS recipient TEXT,
  ADD COLUMN IF NOT EXISTS status TEXT,
  ADD COLUMN IF NOT EXISTS expected_approval_date DATE,
  ADD COLUMN IF NOT EXISTS actual_approval_date DATE,
  ADD COLUMN IF NOT EXISTS hard_copy_location TEXT,
  ADD COLUMN IF NOT EXISTS soft_copy_link TEXT,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;
-- database/schema.sql đặt NOT NULL cho cột này, nhưng dữ liệu thật để trống 67/68 dòng.
ALTER TABLE public.document_tracks ALTER COLUMN document_type DROP NOT NULL;

-- -----------------------------------------------------------------------------
-- field_logs (Nhật ký hiện trường)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.field_logs (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.field_logs
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS task_id UUID,
  ADD COLUMN IF NOT EXISTS "date" DATE,
  ADD COLUMN IF NOT EXISTS weather TEXT,
  ADD COLUMN IF NOT EXISTS temperature TEXT,
  ADD COLUMN IF NOT EXISTS work_completed TEXT,
  ADD COLUMN IF NOT EXISTS equipment_used TEXT,
  ADD COLUMN IF NOT EXISTS workers_present INTEGER DEFAULT 0,
  ADD COLUMN IF NOT EXISTS issues TEXT,
  ADD COLUMN IF NOT EXISTS photos JSONB,
  ADD COLUMN IF NOT EXISTS notes TEXT,
  ADD COLUMN IF NOT EXISTS action TEXT,
  ADD COLUMN IF NOT EXISTS created_by TEXT,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- -----------------------------------------------------------------------------
-- activity_logs (Lịch sử hoạt động)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.activity_logs (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.activity_logs
  ADD COLUMN IF NOT EXISTS user_name TEXT,
  ADD COLUMN IF NOT EXISTS "user" TEXT,
  ADD COLUMN IF NOT EXISTS action TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS project TEXT,
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS icon TEXT,
  ADD COLUMN IF NOT EXISTS badge_bg TEXT,
  ADD COLUMN IF NOT EXISTS icon_color TEXT,
  ADD COLUMN IF NOT EXISTS "timestamp" TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now());

-- -----------------------------------------------------------------------------
-- notifications (Thông báo)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.notifications (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS title TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS message TEXT NOT NULL,
  ADD COLUMN IF NOT EXISTS "read" BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS "type" TEXT,
  ADD COLUMN IF NOT EXISTS icon TEXT,
  ADD COLUMN IF NOT EXISTS "timestamp" TIMESTAMPTZ DEFAULT timezone('utc', now()),
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now());

-- -----------------------------------------------------------------------------
-- direct_messages (Tin nhắn nội bộ) - không có trong database/schema.sql
-- sender_id / receiver_id là TEXT vì dữ liệu cũ có cả username (vd: 'tien').
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.direct_messages (id UUID PRIMARY KEY DEFAULT gen_random_uuid());
ALTER TABLE public.direct_messages
  ADD COLUMN IF NOT EXISTS sender_id TEXT,
  ADD COLUMN IF NOT EXISTS sender_name TEXT,
  ADD COLUMN IF NOT EXISTS sender_avatar TEXT,
  ADD COLUMN IF NOT EXISTS receiver_id TEXT,
  ADD COLUMN IF NOT EXISTS project_code TEXT,
  ADD COLUMN IF NOT EXISTS content TEXT,
  ADD COLUMN IF NOT EXISTS file_url TEXT,
  ADD COLUMN IF NOT EXISTS file_type TEXT,
  ADD COLUMN IF NOT EXISTS read_by JSONB DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT timezone('utc', now());

-- -----------------------------------------------------------------------------
-- app_versions (Phiên bản ứng dụng) - không có trong database/schema.sql
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.app_versions (id INTEGER PRIMARY KEY);
ALTER TABLE public.app_versions
  ADD COLUMN IF NOT EXISTS version TEXT,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT timezone('utc', now());

-- -----------------------------------------------------------------------------
-- KHÓA NGOẠI (giống database/schema.sql)
-- Không tạo FK purchasing_plans.material_plan_id -> material_plans: dữ liệu cũ
-- có 4 dòng trỏ tới kế hoạch vật tư đã bị xóa, DB cũ cũng không ràng buộc cột này.
-- -----------------------------------------------------------------------------
ALTER TABLE public.purchasing_plans DROP CONSTRAINT IF EXISTS purchasing_plans_material_plan_id_fkey;

DO $$
DECLARE
  fk TEXT[];
BEGIN
  FOREACH fk SLICE 1 IN ARRAY ARRAY[
    -- {bảng, cột, bảng tham chiếu, cột tham chiếu, hành động khi xóa}
    ['projects',               'manager_id',   'engineers',      'id',   'SET NULL'],
    ['tasks',                  'project_code', 'projects',       'code', 'CASCADE'],
    ['materials',              'project_code', 'projects',       'code', 'CASCADE'],
    ['inventory_transactions', 'material_id',  'materials',      'id',   'CASCADE'],
    ['issues',                 'project_code', 'projects',       'code', 'CASCADE'],
    ['issue_timeline_logs',    'issue_id',     'issues',         'id',   'CASCADE'],
    ['material_plans',         'project_code', 'projects',       'code', 'CASCADE'],
    ['purchasing_plans',       'project_code', 'projects',       'code', 'CASCADE'],
    ['expenses',               'project_code', 'projects',       'code', 'CASCADE'],
    ['labor_payrolls',         'project_code', 'projects',       'code', 'CASCADE'],
    ['document_tracks',        'project_code', 'projects',       'code', 'CASCADE'],
    ['field_logs',             'project_code', 'projects',       'code', 'CASCADE']
  ]
  LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_constraint
      WHERE conname = fk[1] || '_' || fk[2] || '_fkey'
        AND conrelid = format('public.%I', fk[1])::regclass
    ) THEN
      EXECUTE format(
        'ALTER TABLE public.%I ADD CONSTRAINT %I FOREIGN KEY (%I) REFERENCES public.%I(%I) ON DELETE %s',
        fk[1], fk[1] || '_' || fk[2] || '_fkey', fk[2], fk[3], fk[4], fk[5]
      );
    END IF;
  END LOOP;
END $$;

-- -----------------------------------------------------------------------------
-- CHỈ MỤC
-- -----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_tasks_project_code ON public.tasks(project_code);
CREATE INDEX IF NOT EXISTS idx_materials_project_code ON public.materials(project_code);
CREATE INDEX IF NOT EXISTS idx_inventory_tx_material_id ON public.inventory_transactions(material_id);
CREATE INDEX IF NOT EXISTS idx_issues_project_code ON public.issues(project_code);
CREATE INDEX IF NOT EXISTS idx_material_plans_project_code ON public.material_plans(project_code);
CREATE INDEX IF NOT EXISTS idx_purchasing_plans_project_code ON public.purchasing_plans(project_code);
CREATE INDEX IF NOT EXISTS idx_expenses_project_code ON public.expenses(project_code);
CREATE INDEX IF NOT EXISTS idx_labor_payrolls_project_code ON public.labor_payrolls(project_code);
CREATE INDEX IF NOT EXISTS idx_document_tracks_project_code ON public.document_tracks(project_code);
CREATE INDEX IF NOT EXISTS idx_field_logs_project_code ON public.field_logs(project_code);
CREATE INDEX IF NOT EXISTS idx_activity_logs_timestamp ON public.activity_logs("timestamp" DESC);
CREATE INDEX IF NOT EXISTS idx_direct_messages_created_at ON public.direct_messages(created_at);

-- -----------------------------------------------------------------------------
-- BẢO MẬT (RLS): chỉ người dùng đã đăng nhập (authenticated) được đọc/ghi,
-- giống database/schema.sql. Script import dùng service_role key nên không bị chặn.
-- Viết thẳng từng lệnh ENABLE (không chỉ trong vòng lặp bên dưới) để SQL Editor
-- của Supabase nhận ra bảng đã bật RLS và không hiện hộp thoại "Run and enable RLS".
-- -----------------------------------------------------------------------------
ALTER TABLE public.engineers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.inventory_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.issues ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.issue_timeline_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.material_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchasing_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.labor_payrolls ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.document_tracks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.field_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.direct_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_versions ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'engineers', 'projects', 'project_members', 'tasks', 'materials',
    'inventory_transactions', 'issues', 'issue_timeline_logs', 'material_plans',
    'purchasing_plans', 'expenses', 'labor_payrolls', 'document_tracks',
    'field_logs', 'activity_logs', 'notifications', 'direct_messages', 'app_versions'
  ]
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('DROP POLICY IF EXISTS "Public Full Access" ON public.%I', t);
    EXECUTE format('DROP POLICY IF EXISTS "Authenticated Full Access" ON public.%I', t);
    EXECUTE format(
      'CREATE POLICY "Authenticated Full Access" ON public.%I FOR ALL TO authenticated USING (true) WITH CHECK (true)',
      t
    );
  END LOOP;
END $$;

-- -----------------------------------------------------------------------------
-- REALTIME: các bảng app đang lắng nghe thay đổi (supabase.channel(...))
-- -----------------------------------------------------------------------------
DO $$
DECLARE
  t TEXT;
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    FOREACH t IN ARRAY ARRAY[
      'activity_logs', 'direct_messages', 'engineers', 'expenses',
      'issues', 'notifications', 'projects', 'tasks'
    ]
    LOOP
      IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = t
      ) THEN
        EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', t);
      END IF;
    END LOOP;
  END IF;
END $$;

-- Báo cho API (PostgREST) nạp lại cấu trúc bảng mới ngay.
NOTIFY pgrst, 'reload schema';


-- ==============================================================================
-- PHẦN BỔ SUNG TỪ database/fix_local_missing_columns.sql
-- ==============================================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. BẢNG MATERIAL_PLANS (Kế hoạch vật tư)
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS parent_id UUID;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS project_code TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS project_name TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS stt TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS job_content TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS unit TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS contract_volume NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS tech_spec_model TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS tech_spec_origin TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS tech_spec_status TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS progress_status TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS ordered_volume NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS ordered_status TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS expected_date DATE;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS issue_content TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS issue_status TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS doc_co BOOLEAN DEFAULT false;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS doc_cq BOOLEAN DEFAULT false;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS doc_fire_inspection BOOLEAN DEFAULT false;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS doc_stamp BOOLEAN DEFAULT false;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS dispatch_to_site BOOLEAN DEFAULT false;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS dispatch_date DATE;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS supply_scope TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS notes TEXT;
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS material_plans ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- 2. BẢNG PURCHASING_PLANS (Kế hoạch mua hàng)
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS material_plan_id UUID;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS project_code TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS project_name TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS stt TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS content TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS job_content TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS unit TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS volume_contract NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS volume_order NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS unit_price NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS vat_rate NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS vat_amount NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS total_amount NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS prepay_percent NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS prepay_amount NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS remaining_amount NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS order_status TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS contract_status TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS payment_date DATE;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS invoice_status TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS supplier TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS supplier_quote NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS selected_supplier TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS expected_date DATE;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS delivery_date DATE;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS section_name TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS parent_id UUID;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS cost_paid_amount NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS cost_payment_date DATE;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS cost_payment_method TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS cost_payer_name TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS notes TEXT;
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS purchasing_plans ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- Nếu bảng purchasing_plans có job_content nhưng thiếu content, đồng bộ dữ liệu sang content
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='purchasing_plans' AND column_name='job_content') THEN
        UPDATE purchasing_plans SET content = job_content WHERE content IS NULL OR content = '';
    END IF;
END $$;

-- 3. BẢNG ACTIVITY_LOGS (Lịch sử hoạt động)
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS user_name TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS "user" TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS user_id UUID;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS action TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS project TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS project_code TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS project_name TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS project_id UUID;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS icon TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS badge_bg TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS icon_color TEXT;
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS timestamp TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS activity_logs ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());

-- 4. BẢNG ATTENDANCE_LOGS (Chấm công)
CREATE TABLE IF NOT EXISTS public.attendance_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT,
    user_name TEXT DEFAULT '',
    project_id TEXT,
    project_name TEXT,
    check_in_time TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()),
    check_out_time TIMESTAMP WITH TIME ZONE,
    check_in_image TEXT,
    check_out_image TEXT,
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now())
);

-- 5. BẢNG EXPENSES (Chi phí)
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS project_code TEXT;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS date DATE;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS content TEXT;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS amount NUMERIC DEFAULT 0;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS category TEXT;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS payment_method TEXT;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS requester TEXT;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS status TEXT;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS notes TEXT;
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS expenses ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- 6. BẢNG TASKS
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS project_code TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS project_name TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS purchase_status TEXT DEFAULT '';
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS constr_status TEXT DEFAULT '';
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS issue TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS issue_status TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS is_section_header BOOLEAN DEFAULT false;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS section_name TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS parent_id UUID;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS assigned_engineer_id UUID;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS assigned_engineer_name TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS assigner_id UUID;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS assigner_name TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS reviewer_id UUID;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS reviewer_name TEXT;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS due_date DATE;
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE IF EXISTS tasks ADD COLUMN IF NOT EXISTS updated_by TEXT;

-- 7. LÀM TƯƠI SCHEMA CACHE CỦA POSTGREST SUPABASE
NOTIFY pgrst, 'reload schema';

-- ==============================================================================
-- CỘT / BẢNG MÀ CÁC MIGRATION SAU CẦN CÓ SẴN
-- ==============================================================================
ALTER TABLE public.engineers ADD COLUMN IF NOT EXISTS auth_user_id UUID;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS fund_request_id TEXT;

-- attendance_logs: cùng chính sách RLS và realtime như các bảng khác
ALTER TABLE public.attendance_logs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Authenticated Full Access" ON public.attendance_logs;
CREATE POLICY "Authenticated Full Access" ON public.attendance_logs
  FOR ALL TO authenticated USING (true) WITH CHECK (true);

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime')
     AND NOT EXISTS (
       SELECT 1 FROM pg_publication_tables
       WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'attendance_logs'
     ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.attendance_logs;
  END IF;
END $$;

NOTIFY pgrst, 'reload schema';

;


-- #############################################################################
-- 20261112000000_sync_auth_engineers.sql
-- #############################################################################
-- =========================================================================
-- MIGRATION: THÊM CÁC TRƯỜNG VÀ RÀNG BUỘC ĐỒNG BỘ AUTH CHO BẢNG ENGINEERS
-- =========================================================================

-- 1. Thêm các cột phục vụ quản lý trạng thái tài khoản Auth
ALTER TABLE public.engineers
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS account_status TEXT NOT NULL DEFAULT 'NOT_CREATED',
  ADD COLUMN IF NOT EXISTS sync_error TEXT,
  ADD COLUMN IF NOT EXISTS must_change_password BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS last_synced_at TIMESTAMP WITH TIME ZONE;

-- 2. Thêm ràng buộc kiểm tra giá trị account_status
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'chk_engineers_account_status'
  ) THEN
    ALTER TABLE public.engineers
      ADD CONSTRAINT chk_engineers_account_status
      CHECK (account_status IN ('NOT_CREATED', 'INVITED', 'ACTIVE', 'DISABLED', 'SYNC_ERROR'));
  END IF;
END $$;

-- 3. Đánh index & Unique index an toàn (cho phép null với các bản ghi chưa có email/auth_user_id)
CREATE UNIQUE INDEX IF NOT EXISTS uq_engineers_username_lower
  ON public.engineers (LOWER(TRIM(username)))
  WHERE username IS NOT NULL AND TRIM(username) <> '';

CREATE UNIQUE INDEX IF NOT EXISTS uq_engineers_email_lower
  ON public.engineers (LOWER(TRIM(email)))
  WHERE email IS NOT NULL AND TRIM(email) <> '';

CREATE UNIQUE INDEX IF NOT EXISTS uq_engineers_auth_user_id
  ON public.engineers (auth_user_id)
  WHERE auth_user_id IS NOT NULL;

-- 4. Cập nhật trạng thái cho các bản ghi hiện tại
UPDATE public.engineers
SET account_status = 'ACTIVE', is_active = true
WHERE auth_user_id IS NOT NULL;

UPDATE public.engineers
SET account_status = 'NOT_CREATED', is_active = true
WHERE auth_user_id IS NULL AND (account_status IS NULL OR account_status = 'NOT_CREATED');

-- 5. Cho phép trigger và RLS cập nhật an toàn
NOTIFY pgrst, 'reload schema';

;


-- #############################################################################
-- 20261116000000_setup_multi_tenant_saas.sql
-- #############################################################################
-- ==============================================================================
-- BƯỚC 1: TẠO BẢNG COMPANIES, MODULES VÀ COMPANY_MODULES
-- ==============================================================================

-- 1. Bảng công ty / tenant thuê phần mềm
CREATE TABLE IF NOT EXISTS public.companies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    tax_code VARCHAR(50),
    slogan VARCHAR(255),
    logo_url TEXT,
    plan VARCHAR(50) DEFAULT 'standard', -- 'trial', 'standard', 'professional', 'enterprise'
    status VARCHAR(50) DEFAULT 'active', -- 'active', 'suspended', 'expired'
    admin_email VARCHAR(255) NOT NULL,
    admin_phone VARCHAR(50),
    max_users INT DEFAULT 20,
    max_storage_gb INT DEFAULT 10,
    start_date DATE DEFAULT CURRENT_DATE,
    expiry_date DATE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Bảng định nghĩa danh mục module hệ thống
CREATE TABLE IF NOT EXISTS public.modules (
    id VARCHAR(50) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    category VARCHAR(50),
    is_core BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Bảng cấp module cho từng công ty
CREATE TABLE IF NOT EXISTS public.company_modules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
    module_id VARCHAR(50) NOT NULL REFERENCES public.modules(id) ON DELETE CASCADE,
    is_enabled BOOLEAN DEFAULT TRUE,
    start_date DATE DEFAULT CURRENT_DATE,
    expiry_date DATE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(company_id, module_id)
);

-- ==============================================================================
-- BƯỚC 2: KHỞI TẠO DỮ LIỆU CÔNG TY MẶC ĐỊNH TITSMART VÀ CÁC MODULE
-- ==============================================================================

-- 1. Thêm công ty mặc định TITSMART (sử dụng UUID cố định để dễ mapping)
INSERT INTO public.companies (
    id,
    code,
    name,
    slogan,
    plan,
    status,
    admin_email,
    max_users,
    max_storage_gb
)
VALUES (
    '00000000-0000-0000-0000-000000000001',
    'TITSMART',
    'CÔNG TY CỔ PHẦN TITSMART',
    'NÂNG TẦM CUỘC SỐNG - HƯỚNG ĐẾN TƯƠNG LAI',
    'enterprise',
    'active',
    'admin@titsmart.vn',
    999,
    100
)
ON CONFLICT (code) DO NOTHING;

-- 2. Đăng ký danh sách module cốt lõi của phần mềm
INSERT INTO public.modules (id, name, description, category, is_core) VALUES
    ('PROJECTS', 'Quản lý Dự án', 'Danh sách dự án, cấu hình thành viên, ngân sách', 'Core', TRUE),
    ('TASKS', 'Quản lý Tiến độ', 'Bảng phân công công việc, WBS, tiến độ thi công', 'Core', TRUE),
    ('MATERIALS', 'Kế hoạch Vật tư', 'Bảng bóc tách khối lượng và chủng loại vật tư', 'Operation', TRUE),
    ('PURCHASING', 'Mua sắm & Đặt hàng', 'Theo dõi đặt hàng, đơn giá, nhà cung cấp, thanh toán mua sắm', 'Operation', FALSE),
    ('EXPENSES', 'Chi phí & Quỹ dự án', 'Quản lý chi phí công trình, văn phòng, duyệt cấp/ứng quỹ', 'Finance', FALSE),
    ('LABOR', 'Lương công nhật', 'Quản lý chấm công và chi trả nhân công nhật tại công trình', 'Finance', FALSE),
    ('INVENTORY', 'Kho Dự án', 'Quản lý xuất nhập tồn vật tư theo kho công trình', 'Operation', FALSE),
    ('DOCUMENTS', 'Hồ sơ pháp lý & Chứng từ', 'Quản lý biên bản nghiệm thu, CO/CQ, hồ sơ dự án', 'Documentation', FALSE),
    ('DIAGRAM', 'Thư viện Sơ đồ kỹ thuật', 'Sơ đồ một sợi trạm biến áp, bản vẽ hoàn công', 'Technical', FALSE),
    ('FIELD_LOGS', 'Nhật ký Hiện trường', 'Hình ảnh thực địa, chấm công GPS, ghi nhận sự cố', 'Operation', FALSE),
    ('PERSONNEL', 'Quản lý Nhân sự', 'Danh sách nhân viên, thông tin liên lạc, cấp bậc', 'HR', FALSE),
    ('ATTENDANCE', 'Chấm công & Nghỉ phép', 'Quy chế nghỉ phép, ngày nghỉ tích lũy, duyệt phép 2 cấp', 'HR', FALSE),
    ('CHAT', 'Nhắn tin Nội bộ', 'Trò chuyện theo dự án, trao đổi công việc theo thời gian thực', 'Communication', FALSE)
ON CONFLICT (id) DO NOTHING;

-- 3. Cấp toàn bộ module cho công ty mặc định TITSMART
INSERT INTO public.company_modules (company_id, module_id, is_enabled)
SELECT '00000000-0000-0000-0000-000000000001', id, TRUE
FROM public.modules
ON CONFLICT (company_id, module_id) DO NOTHING;

-- ==============================================================================
-- BƯỚC 3 & 4: THÊM CỘT COMPANY_ID VÀ GÁN DỮ LIỆU HIỆN TẠI VÀO TITSMART
-- (Không bật RLS ở giai đoạn này - dữ liệu hiển thị an toàn 100%)
-- ==============================================================================

-- 1. Bảng engineers (Nhân sự)
ALTER TABLE public.engineers 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id),
ADD COLUMN IF NOT EXISTS platform_role VARCHAR(50) DEFAULT 'user',
ADD COLUMN IF NOT EXISTS company_role VARCHAR(50);

-- Gán toàn bộ engineers hiện tại vào TITSMART
UPDATE public.engineers 
SET company_id = '00000000-0000-0000-0000-000000000001'
WHERE company_id IS NULL;

-- Cập nhật tài khoản admin hệ thống
UPDATE public.engineers 
SET platform_role = 'super_admin', company_role = 'company_admin'
WHERE username = 'admin' OR email = 'admin@titsmart.vn';

-- Cập nhật vai trò công ty cho các tài khoản hiện có
UPDATE public.engineers
SET company_role = CASE
    WHEN LOWER(role) LIKE '%giám đốc%' OR role = 'director' THEN 'director'
    WHEN LOWER(role) LIKE '%quản lý%' OR role = 'pm' THEN 'pm'
    WHEN LOWER(role) LIKE '%kỹ sư%' OR role = 'engineer' THEN 'engineer'
    WHEN LOWER(role) LIKE '%kế toán%' THEN 'accountant'
    ELSE 'staff'
END
WHERE company_role IS NULL;

-- 2. Bảng projects (Dự án)
ALTER TABLE public.projects 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.projects 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 3. Bảng tasks (Công việc / Tiến độ)
ALTER TABLE public.tasks 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.tasks 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 4. Bảng material_plans (Kế hoạch vật tư)
ALTER TABLE public.material_plans 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.material_plans 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 5. Bảng purchasing_plans (Mua sắm)
ALTER TABLE public.purchasing_plans 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.purchasing_plans 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 6. Bảng expenses (Chi phí & Đề xuất cấp quỹ)
ALTER TABLE public.expenses 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.expenses 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 7. Bảng labor_payrolls (Lương công nhật)
ALTER TABLE public.labor_payrolls 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.labor_payrolls 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 8. Bảng materials (Kho vật tư)
ALTER TABLE public.materials 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.materials 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 9. Bảng field_logs (Nhật ký hiện trường)
ALTER TABLE public.field_logs 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.field_logs 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 10. Bảng document_tracks (Chứng từ / Hồ sơ)
ALTER TABLE public.document_tracks 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.document_tracks 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 11. Bảng activity_logs (Nhật ký hoạt động)
ALTER TABLE public.activity_logs 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.activity_logs 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 12. Bảng notifications (Thông báo)
ALTER TABLE public.notifications 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.notifications 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- 13. Bảng direct_messages (Tin nhắn nội bộ)
ALTER TABLE public.direct_messages 
ADD COLUMN IF NOT EXISTS company_id UUID REFERENCES public.companies(id);

UPDATE public.direct_messages 
SET company_id = '00000000-0000-0000-0000-000000000001' 
WHERE company_id IS NULL;

-- Tạo index để tối ưu tốc độ truy vấn theo công ty
CREATE INDEX IF NOT EXISTS idx_engineers_company_id ON public.engineers(company_id);
CREATE INDEX IF NOT EXISTS idx_projects_company_id ON public.projects(company_id);
CREATE INDEX IF NOT EXISTS idx_tasks_company_id ON public.tasks(company_id);
CREATE INDEX IF NOT EXISTS idx_expenses_company_id ON public.expenses(company_id);
CREATE INDEX IF NOT EXISTS idx_material_plans_company_id ON public.material_plans(company_id);
CREATE INDEX IF NOT EXISTS idx_purchasing_plans_company_id ON public.purchasing_plans(company_id);
CREATE INDEX IF NOT EXISTS idx_company_modules_company_id ON public.company_modules(company_id);

;


-- #############################################################################
-- 20261116000001_complete_multi_tenant_database.sql
-- #############################################################################
-- ==============================================================================
-- WORKCORE MULTI-TENANT ARCHITECTURE DATABASE MIGRATION SCRIPT
-- TARGET: LOCAL SUPABASE DEVELOPMENT DATABASE
-- PHẠM VI: CÔ LẬP TOÀN DIỆN CÁC DOANH NGHIỆP THEO COMPANY_ID
-- ==============================================================================

-- 1. Đảm bảo extension UUID có sẵn
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- PHẦN 1: BẢNG CÔNG TY & GÓI DỊCH VỤ (COMPANIES)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.companies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    tax_code VARCHAR(50),
    slogan VARCHAR(255),
    logo_url TEXT,
    hotline VARCHAR(50),
    address TEXT,
    plan VARCHAR(50) DEFAULT 'standard', -- 'trial', 'standard', 'professional', 'enterprise'
    status VARCHAR(50) DEFAULT 'active', -- 'active', 'suspended', 'expired'
    admin_email VARCHAR(255) NOT NULL,
    admin_phone VARCHAR(50),
    max_users INT DEFAULT 25,
    max_storage_gb INT DEFAULT 20,
    start_date DATE DEFAULT CURRENT_DATE,
    expiry_date DATE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ==============================================================================
-- PHẦN 2: BẢNG THÀNH VIÊN CÔNG TY (COMPANY_USERS)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.company_users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
    user_id UUID, -- Khóa ngoại trỏ tới auth.users hoặc engineers.id
    email VARCHAR(255) NOT NULL,
    username VARCHAR(100),
    company_role VARCHAR(50) DEFAULT 'staff', -- 'company_admin', 'staff'
    status VARCHAR(50) DEFAULT 'active', -- 'active', 'locked', 'invited'
    joined_at TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(company_id, email)
);

-- ==============================================================================
-- PHẦN 3: BẢNG MODULES & CẤP PHÉP (MODULES, COMPANY_MODULES)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.modules (
    id VARCHAR(50) PRIMARY KEY,
    key VARCHAR(50) UNIQUE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    category VARCHAR(50),
    is_active BOOLEAN DEFAULT TRUE,
    is_core BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.company_modules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
    module_id VARCHAR(50) NOT NULL REFERENCES public.modules(id) ON DELETE CASCADE,
    enabled BOOLEAN DEFAULT TRUE,
    is_enabled BOOLEAN DEFAULT TRUE, -- Giữ cả 2 trường để tương thích ngược
    starts_at DATE DEFAULT CURRENT_DATE,
    expires_at DATE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(company_id, module_id)
);

-- Ba bảng trên có thể đã được tạo trước bởi 20261116000000_setup_multi_tenant_saas.sql
-- (bản cũ, ít cột hơn) nên CREATE TABLE IF NOT EXISTS ở trên bị bỏ qua: bổ sung cột còn thiếu.
ALTER TABLE public.companies
    ADD COLUMN IF NOT EXISTS hotline VARCHAR(50),
    ADD COLUMN IF NOT EXISTS address TEXT;
ALTER TABLE public.modules
    ADD COLUMN IF NOT EXISTS key VARCHAR(50) UNIQUE,
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT TRUE;
ALTER TABLE public.company_modules
    ADD COLUMN IF NOT EXISTS enabled BOOLEAN DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS starts_at DATE DEFAULT CURRENT_DATE,
    ADD COLUMN IF NOT EXISTS expires_at DATE;

-- ==============================================================================
-- PHẦN 4: CÁC BẢNG CẤU HÌNH NỘI BỘ RIÊNG BIỆT CỦA CÔNG TY
-- ==============================================================================

-- 4.1 Thương hiệu nội bộ của từng công ty
CREATE TABLE IF NOT EXISTS public.company_branding (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL UNIQUE REFERENCES public.companies(id) ON DELETE CASCADE,
    company_name VARCHAR(255) NOT NULL,
    company_slogan VARCHAR(255),
    company_logo TEXT,
    hotline VARCHAR(50),
    email VARCHAR(255),
    address TEXT,
    updated_by VARCHAR(100),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4.2 Danh mục loại dự án nội bộ của từng công ty
CREATE TABLE IF NOT EXISTS public.company_project_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    sort_order INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(company_id, name)
);

-- 4.3 Danh mục trạng thái công việc nội bộ của từng công ty
CREATE TABLE IF NOT EXISTS public.company_task_statuses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    color_code VARCHAR(50) DEFAULT '#3b82f6',
    is_completed_status BOOLEAN DEFAULT FALSE,
    sort_order INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(company_id, name)
);

-- 4.4 Danh mục chi phí nội bộ của từng công ty
CREATE TABLE IF NOT EXISTS public.company_expense_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES public.companies(id) ON DELETE CASCADE,
    name VARCHAR(150) NOT NULL,
    code VARCHAR(50),
    sort_order INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(company_id, name)
);

-- 4.5 Cài đặt quy trình & tiện ích nội bộ của từng công ty
CREATE TABLE IF NOT EXISTS public.company_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL UNIQUE REFERENCES public.companies(id) ON DELETE CASCADE,
    allow_direct_fund_approval BOOLEAN DEFAULT FALSE,
    allow_dual_checker_reviewer BOOLEAN DEFAULT FALSE,
    default_accountant_id UUID,
    default_accountant_name VARCHAR(255),
    updated_by VARCHAR(100),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ==============================================================================
-- PHẦN 5: KHỞI TẠO CÔNG TY MẶC ĐỊNH & MODULES CHUẨN
-- ==============================================================================

-- 5.1 Tạo tenant mặc định (TITSMART) nếu chưa có
INSERT INTO public.companies (
    id, code, name, slogan, plan, status, admin_email, max_users, max_storage_gb
) VALUES (
    '00000000-0000-0000-0000-000000000001',
    'DEFAULT',
    'CÔNG TY CỔ PHẦN TITSMART',
    'NÂNG TẦM CUỘC SỐNG - HƯỚNG ĐẾN TƯƠNG LAI',
    'enterprise',
    'active',
    'admin@titsmart.vn',
    999,
    100
) ON CONFLICT DO NOTHING; -- trùng id (đã tạo với code TITSMART) hoặc trùng code đều bỏ qua

-- Đồng bộ ID mặc định cho code TITSMART nếu đã tồn tại
UPDATE public.companies 
SET code = 'TITSMART' 
WHERE id = '00000000-0000-0000-0000-000000000001';

-- 5.2 Khởi tạo danh mục 13 Modules chuẩn
INSERT INTO public.modules (id, key, name, description, category, is_active, is_core) VALUES
    ('PROJECTS', 'projects', 'Quản lý Dự án', 'Danh mục dự án, thông tin hợp đồng và ngân sách', 'Core', TRUE, TRUE),
    ('TASKS', 'tasks', 'Quản lý Tiến độ', 'Phân công công việc, WBS, tiến độ và giao việc', 'Core', TRUE, TRUE),
    ('MATERIALS', 'materials', 'Kế hoạch Vật tư', 'Bảng bóc tách khối lượng vật tư và nhu cầu thi công', 'Supply', TRUE, FALSE),
    ('PURCHASING', 'purchasing', 'Mua sắm & Đặt hàng', 'Theo dõi đặt hàng, đơn vị cung cấp và giao nhận', 'Supply', TRUE, FALSE),
    ('EXPENSES', 'expenses', 'Chi phí & Tạm ứng', 'Quản lý phiếu chi, hoàn ứng công trình', 'Finance', TRUE, FALSE),
    ('FUND_REQUEST', 'fund_request', 'Duyệt cấp quỹ', 'Quy trình kiểm tra, phê duyệt và chi tiền đa cấp', 'Finance', TRUE, FALSE),
    ('LABOR_PAYROLL', 'labor_payroll', 'Nhân công thuê ngoài', 'Bảng thanh toán tiền công thợ và chấm công nhật', 'Finance', TRUE, FALSE),
    ('FIELD_LOGS', 'field_logs', 'Nhật ký Hiện trường', 'Nhật ký thi công, thời tiết, nhân lực và sự cố công trình', 'Operations', TRUE, FALSE),
    ('DOCUMENTS', 'documents', 'Hồ sơ & Luân chuyển', 'Theo dõi chuyển giao chứng từ, hợp đồng và hóa đơn', 'Operations', TRUE, FALSE),
    ('INVENTORY', 'inventory', 'Quản lý Kho', 'Xuất nhập tồn kho vật tư và công cụ dụng cụ', 'Supply', TRUE, FALSE),
    ('ATTENDANCE', 'attendance', 'Chấm công & Nghỉ phép', 'Chấm công GPS, đơn xin nghỉ phép và phê duyệt', 'HR', TRUE, FALSE),
    ('REPORTS', 'reports', 'Báo cáo Quản trị', 'Phân tích dòng tiền, tiến độ và hiệu suất thi công', 'Analytics', TRUE, FALSE),
    ('SETTINGS', 'settings', 'Cài đặt Nội bộ', 'Cấu hình công ty, thương hiệu và phân quyền', 'Core', TRUE, TRUE)
ON CONFLICT (id) DO UPDATE SET
    key = EXCLUDED.key,
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    is_active = EXCLUDED.is_active,
    is_core = EXCLUDED.is_core;

-- 5.3 Cấp toàn bộ modules cho công ty mặc định
INSERT INTO public.company_modules (company_id, module_id, enabled, is_enabled)
SELECT '00000000-0000-0000-0000-000000000001', id, TRUE, TRUE
FROM public.modules
ON CONFLICT (company_id, module_id) DO NOTHING;

-- 5.4 Khởi tạo danh mục nội bộ mặc định cho công ty mặc định
INSERT INTO public.company_project_categories (company_id, name, sort_order) VALUES
    ('00000000-0000-0000-0000-000000000001', 'Xây dựng Dân dụng', 1),
    ('00000000-0000-0000-0000-000000000001', 'Cơ điện M&E', 2),
    ('00000000-0000-0000-0000-000000000001', 'Hạ tầng Giao thông', 3),
    ('00000000-0000-0000-0000-000000000001', 'Nội thất & Hoàn thiện', 4)
ON CONFLICT (company_id, name) DO NOTHING;

INSERT INTO public.company_expense_categories (company_id, name, sort_order) VALUES
    ('00000000-0000-0000-0000-000000000001', 'Vật tư / Thiết bị', 1),
    ('00000000-0000-0000-0000-000000000001', 'TT Tiền công thợ', 2),
    ('00000000-0000-0000-0000-000000000001', 'Ăn uống / Tiếp khách', 3),
    ('00000000-0000-0000-0000-000000000001', 'Xăng xe / Đi lại', 4),
    ('00000000-0000-0000-0000-000000000001', 'Văn phòng phẩm', 5)
ON CONFLICT (company_id, name) DO NOTHING;

-- ==============================================================================
-- PHẦN 6: GÁN VÀ BACKFILL COMPANY_ID VÀO CÁC BẢNG NGHIỆP VỤ CÒN LẠI
-- ==============================================================================

-- 6.1 Bảng attendance_logs (Chấm công)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'attendance_logs' AND column_name = 'company_id') THEN
        ALTER TABLE public.attendance_logs ADD COLUMN company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE;
    END IF;
END $$;
UPDATE public.attendance_logs SET company_id = '00000000-0000-0000-0000-000000000001' WHERE company_id IS NULL;

-- 6.2 Bảng inventory_transactions (Giao dịch kho)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'inventory_transactions' AND column_name = 'company_id') THEN
        ALTER TABLE public.inventory_transactions ADD COLUMN company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE;
    END IF;
END $$;
UPDATE public.inventory_transactions SET company_id = '00000000-0000-0000-0000-000000000001' WHERE company_id IS NULL;

-- 6.3 Bảng issues (Sự cố hiện trường)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'issues' AND column_name = 'company_id') THEN
        ALTER TABLE public.issues ADD COLUMN company_id UUID REFERENCES public.companies(id) ON DELETE CASCADE;
    END IF;
END $$;
UPDATE public.issues SET company_id = '00000000-0000-0000-0000-000000000001' WHERE company_id IS NULL;

-- 6.4 Đồng bộ company_users từ bảng engineers
INSERT INTO public.company_users (company_id, user_id, email, username, company_role, status)
SELECT 
    COALESCE(company_id, '00000000-0000-0000-0000-000000000001'),
    id,
    COALESCE(NULLIF(email, ''), username || '@titsmart.vn'),
    username,
    COALESCE(company_role, CASE WHEN role = 'admin' THEN 'company_admin' ELSE 'staff' END),
    CASE WHEN is_active = FALSE THEN 'locked' ELSE 'active' END
FROM public.engineers
WHERE email IS NOT NULL AND email != ''
ON CONFLICT (company_id, email) DO UPDATE SET
    user_id = EXCLUDED.user_id,
    company_role = EXCLUDED.company_role,
    status = EXCLUDED.status;

-- ==============================================================================
-- PHẦN 7: TẠO INDEXES TỐI ƯU TRUY VẤN THEO COMPANY_ID
-- ==============================================================================
CREATE INDEX IF NOT EXISTS idx_companies_code ON public.companies(code);
CREATE INDEX IF NOT EXISTS idx_company_users_comp_email ON public.company_users(company_id, email);
CREATE INDEX IF NOT EXISTS idx_company_modules_lookup ON public.company_modules(company_id, module_id);
CREATE INDEX IF NOT EXISTS idx_attendance_logs_comp ON public.attendance_logs(company_id);
CREATE INDEX IF NOT EXISTS idx_inventory_trans_comp ON public.inventory_transactions(company_id);
CREATE INDEX IF NOT EXISTS idx_issues_comp ON public.issues(company_id);
CREATE INDEX IF NOT EXISTS idx_engineers_comp ON public.engineers(company_id);
CREATE INDEX IF NOT EXISTS idx_projects_comp ON public.projects(company_id);
CREATE INDEX IF NOT EXISTS idx_tasks_comp ON public.tasks(company_id);
CREATE INDEX IF NOT EXISTS idx_expenses_comp ON public.expenses(company_id);
CREATE INDEX IF NOT EXISTS idx_activity_logs_comp ON public.activity_logs(company_id);

-- ==============================================================================
-- PHẦN 8: HƯỚNG DẪN / HÀM HELPER HỖ TRỢ ROW LEVEL SECURITY (RLS)
-- ==============================================================================

-- Hàm lấy company_id của user hiện tại từ JWT hoặc profile
CREATE OR REPLACE FUNCTION public.get_current_user_company_id()
RETURNS UUID AS $$
DECLARE
    cid UUID;
BEGIN
    -- 1. Ưu tiên đọc từ app_metadata trong JWT token
    cid := NULLIF((current_setting('request.jwt.claims', true)::jsonb -> 'app_metadata' ->> 'company_id'), '')::UUID;
    IF cid IS NOT NULL THEN
        RETURN cid;
    END IF;

    -- 2. Đọc từ bảng engineers nếu user đã xác thực qua auth.uid()
    SELECT company_id INTO cid FROM public.engineers WHERE auth_user_id = auth.uid() LIMIT 1;
    IF cid IS NOT NULL THEN
        RETURN cid;
    END IF;

    -- 3. Mặc định fallback về tenant TITSMART an toàn
    RETURN '00000000-0000-0000-0000-000000000001'::UUID;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

;


-- #############################################################################
-- 20261126000000_create_departments_and_transfer_history.sql
-- #############################################################################
-- Migration: Hệ thống quản lý Phòng ban (Departments) & Lịch sử luân chuyển nhân sự
-- Ngày tạo: 2026-11-26

-- 1. Bảng phòng ban (departments)
CREATE TABLE IF NOT EXISTS public.departments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL,
    description TEXT,
    manager_id UUID REFERENCES public.engineers(id) ON DELETE SET NULL,
    manager_name TEXT,
    status TEXT NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'INACTIVE')),
    sort_order INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- Index tra cứu phòng ban
CREATE INDEX IF NOT EXISTS idx_departments_code ON public.departments(code);
CREATE INDEX IF NOT EXISTS idx_departments_status ON public.departments(status);

-- 2. Bổ sung liên kết phòng ban vào bảng nhân sự engineers
ALTER TABLE public.engineers
    ADD COLUMN IF NOT EXISTS department_id UUID REFERENCES public.departments(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS department_code TEXT,
    ADD COLUMN IF NOT EXISTS department_name TEXT;

CREATE INDEX IF NOT EXISTS idx_engineers_department_id ON public.engineers(department_id);

-- 3. Bảng lịch sử điều chuyển phòng ban (department_transfer_history)
CREATE TABLE IF NOT EXISTS public.department_transfer_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    engineer_id UUID NOT NULL REFERENCES public.engineers(id) ON DELETE CASCADE,
    engineer_name TEXT NOT NULL,
    from_department_id UUID REFERENCES public.departments(id) ON DELETE SET NULL,
    from_department_name TEXT,
    to_department_id UUID REFERENCES public.departments(id) ON DELETE SET NULL,
    to_department_name TEXT NOT NULL,
    transferred_by_id UUID REFERENCES public.engineers(id) ON DELETE SET NULL,
    transferred_by_name TEXT,
    transfer_date TIMESTAMPTZ DEFAULT now(),
    reason TEXT NOT NULL,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_dept_transfer_eng ON public.department_transfer_history(engineer_id);
CREATE INDEX IF NOT EXISTS idx_dept_transfer_date ON public.department_transfer_history(transfer_date);

-- 4. Tạo phòng ban mặc định: "Chưa phân phòng" để lưu dữ liệu cũ
INSERT INTO public.departments (code, name, description, status, sort_order)
VALUES ('PB-UNASSIGNED', 'Chưa phân phòng', 'Phòng ban mặc định cho nhân sự chưa được phân vào phòng cụ thể', 'ACTIVE', 999)
ON CONFLICT (code) DO NOTHING;

-- Gán các nhân sự hiện chưa có department_id vào phòng Chưa phân phòng
DO $$
DECLARE
    unassigned_id UUID;
BEGIN
    SELECT id INTO unassigned_id FROM public.departments WHERE code = 'PB-UNASSIGNED' LIMIT 1;
    IF unassigned_id IS NOT NULL THEN
        UPDATE public.engineers
        SET department_id = unassigned_id,
            department_code = 'PB-UNASSIGNED',
            department_name = 'Chưa phân phòng'
        WHERE department_id IS NULL;
    END IF;
END $$;

;


-- #############################################################################
-- 20261126000001_fund_request_rpc.sql
-- #############################################################################
-- ==============================================================================
-- MIGRATION: TẠO RPC create_fund_request / review_fund_request + RLS activity_logs
-- Nguồn: supabase/snippets/Untitled query 222.sql (đã chạy tay trên Supabase cloud).
-- review_fund_request được thay bằng bản mới ở 20261126000002_secure_fund_request_rpc_and_discrepancy.sql
-- ==============================================================================

-- ==============================================================================
-- MIGRATION SCRIPT: PHÂN TÁCH HOÀN TOÀN FUND_REQUEST VÀ FUND_REQUEST_AUDIT
-- BẢO ĐẢM ATOMIC TRANSACTION, RLS VÀ KHÔNG BAO GIỜ NHÂN BẢN YÊU CẦU CẤP QUỸ
-- ==============================================================================

-- 1. BẢO ĐẢM CỘT fund_request_id TRÊN EXPENSES VÀ CỘT auth_user_id TRÊN ENGINEERS
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS fund_request_id text;
ALTER TABLE public.engineers ADD COLUMN IF NOT EXISTS auth_user_id uuid;

CREATE UNIQUE INDEX IF NOT EXISTS idx_expenses_unique_fund_request_id 
ON public.expenses (fund_request_id) 
WHERE fund_request_id IS NOT NULL AND fund_request_id <> '';

-- Tự động đồng bộ mapping giữa auth.users và engineers theo email hoặc username nếu chưa map
-- Dùng EXECUTE động trong khối DO để tránh parse error khi ALTER TABLE chạy trong cùng batch
-- (Không viết ký hiệu đô-la kép trong comment: SQL Editor của Supabase hiểu nhầm là mở chuỗi,
--  rồi coi các SELECT ... INTO trong hàm bên dưới là lệnh tạo bảng.)
DO $$
BEGIN
  EXECUTE '
    UPDATE public.engineers e
    SET auth_user_id = u.id
    FROM auth.users u
    WHERE e.auth_user_id IS NULL
      AND (
        (e.email IS NOT NULL AND lower(e.email) = lower(u.email))
        OR (e.username IS NOT NULL AND lower(u.email) = lower(e.username || ''@titsmart.vn''))
      );
  ';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'Mapping auth_user_id warning: %', SQLERRM;
END $$;

-- 2. HÀM RPC TẠO YÊU CẦU CẤP QUỸ CHÍNH THỨC
-- Gồm: 1 bản ghi FUND_REQUEST chính (dữ liệu trạng thái) + 1 bản ghi FUND_REQUEST_AUDIT (nhật ký)
CREATE OR REPLACE FUNCTION public.create_fund_request(
  p_project_code text,
  p_project_name text,
  p_amount numeric,
  p_type text,
  p_purpose text,
  p_needed_date text,
  p_checker_id text DEFAULT NULL,
  p_checker_name text DEFAULT NULL,
  p_checker_title text DEFAULT NULL,
  p_reviewer_id text DEFAULT NULL,
  p_reviewer_name text DEFAULT NULL,
  p_reviewer_title text DEFAULT NULL,
  p_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_auth_uid uuid;
  v_user_id text;
  v_user_name text;
  v_user_role text;
  v_user_title text;
  v_initial_status text;
  v_now text;
  v_action jsonb;
  v_history jsonb;
  v_inserted_id uuid;
  v_audit_action_text text;
BEGIN
  -- 1. Lấy auth.uid() từ JWT session Supabase
  v_auth_uid := auth.uid();
  IF v_auth_uid IS NULL THEN
    RAISE EXCEPTION 'Lỗi xác thực: Chưa đăng nhập hoặc phiên làm việc Supabase không hợp lệ.';
  END IF;

  -- 2. Lấy thông tin người tạo từ bảng engineers
  SELECT COALESCE(auth_user_id::text, id::text), name, role, title
  INTO v_user_id, v_user_name, v_user_role, v_user_title
  FROM public.engineers
  WHERE auth_user_id = v_auth_uid OR id::text = v_auth_uid::text
  LIMIT 1;

  IF v_user_id IS NULL THEN
    v_user_id := v_auth_uid::text;
    v_user_name := 'User ' || substring(v_user_id from 1 for 8);
    v_user_role := 'engineer';
    v_user_title := 'Nhân sự';
  END IF;

  -- 3. Kiểm tra các tham số bắt buộc
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Nghiệp vụ: Số tiền đề nghị cấp quỹ phải lớn hơn 0.';
  END IF;
  IF p_purpose IS NULL OR trim(p_purpose) = '' THEN
    RAISE EXCEPTION 'Nghiệp vụ: Mục đích sử dụng không được để trống.';
  END IF;
  IF p_needed_date IS NULL OR trim(p_needed_date) = '' THEN
    RAISE EXCEPTION 'Nghiệp vụ: Ngày cần tiền không được để trống.';
  END IF;
  IF p_reviewer_id IS NULL OR trim(p_reviewer_id) = '' THEN
    RAISE EXCEPTION 'Nghiệp vụ: Bắt buộc phải chọn Người duyệt cuối cùng.';
  END IF;

  -- Người tạo không được tự chọn mình làm người kiểm tra hoặc người duyệt
  IF (p_checker_id IS NOT NULL AND (p_checker_id = v_user_id OR p_checker_id = v_auth_uid::text)) THEN
    RAISE EXCEPTION 'Phân quyền: Bạn không được tự chọn mình làm Người kiểm tra.';
  END IF;
  IF (p_reviewer_id = v_user_id OR p_reviewer_id = v_auth_uid::text) THEN
    RAISE EXCEPTION 'Phân quyền: Bạn không được tự chọn mình làm Người duyệt.';
  END IF;

  v_now := to_char(now(), 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"');
  v_initial_status := CASE WHEN (p_checker_id IS NOT NULL AND trim(p_checker_id) <> '') THEN 'PENDING_CHECK' ELSE 'CHECKED_WAITING_APPROVAL' END;

  v_history := jsonb_build_array(
    jsonb_build_object(
      'action', 'TẠO YÊU CẦU',
      'actorId', v_user_id,
      'actorName', v_user_name,
      'actorRole', COALESCE(v_user_title, v_user_role, 'Người tạo'),
      'timestamp', v_now,
      'note', COALESCE(p_note, p_purpose)
    )
  );

  v_action := jsonb_build_object(
    'projectCode', p_project_code,
    'projectName', COALESCE(p_project_name, p_project_code),
    'amount', p_amount,
    'type', COALESCE(p_type, 'Tạm ứng'),
    'purpose', p_purpose,
    'neededDate', p_needed_date,
    'creatorId', v_user_id,
    'creatorName', v_user_name,
    'creatorTitle', COALESCE(v_user_title, v_user_role, 'Nhân sự'),
    'checkerId', COALESCE(p_checker_id, ''),
    'checkerName', COALESCE(p_checker_name, ''),
    'checkerTitle', COALESCE(p_checker_title, ''),
    'reviewerId', p_reviewer_id,
    'reviewerName', COALESCE(p_reviewer_name, ''),
    'reviewerTitle', COALESCE(p_reviewer_title, ''),
    'accountantId', '',
    'accountantName', '',
    'note', COALESCE(p_note, ''),
    'status', v_initial_status,
    'history', v_history,
    'createdAt', v_now
  );

  -- 4. BẢN GHI DUY NHẤT LƯU YÊU CẦU CẤP QUỸ: icon = 'FUND_REQUEST'
  INSERT INTO public.activity_logs (
    "user",
    project,
    icon,
    action,
    timestamp
  ) VALUES (
    v_user_name,
    COALESCE(p_project_name, p_project_code, 'Cấp quỹ'),
    'FUND_REQUEST',
    v_action::text,
    now()
  )
  RETURNING id INTO v_inserted_id;

  -- 5. BẢN GHI LỊCH SỬ THAO TÁC AUDIT LOG CHO DỰ ÁN: icon = 'FUND_REQUEST_AUDIT'
  -- Bản ghi này phục vụ modal "Danh sách người cập nhật & Lịch sử thao tác", KHÔNG ĐƯA VÀO fundRequests.getAll()
  v_audit_action_text := 'Tạo yêu cầu cấp quỹ ' || to_char(p_amount, 'FM999,999,999,999') || ' đ (' || COALESCE(p_type, 'Tạm ứng') || '): ' || p_purpose;
  
  INSERT INTO public.activity_logs (
    "user",
    project,
    icon,
    action,
    timestamp,
    badge_bg,
    icon_color
  ) VALUES (
    v_user_name,
    COALESCE(p_project_code, 'COMPANY'),
    'FUND_REQUEST_AUDIT',
    v_audit_action_text,
    now(),
    'bg-blue-50',
    'text-blue-600'
  );

  RETURN jsonb_build_object('id', v_inserted_id, 'action', v_action);
END;
$$;

-- 3. HÀM RPC PHÊ DUYỆT CẤP QUỸ, GHI AUDIT LOG VÀ TÍNH NGUYÊN TỬ (ATOMIC)
CREATE OR REPLACE FUNCTION public.review_fund_request(
  p_request_id uuid,
  p_target_status text,
  p_accountant_id text DEFAULT NULL,
  p_accountant_name text DEFAULT NULL,
  p_transfer_amount numeric DEFAULT NULL,
  p_transfer_date text DEFAULT NULL,
  p_transaction_code text DEFAULT NULL,
  p_transfer_doc_url text DEFAULT NULL,
  p_transfer_note text DEFAULT NULL,
  p_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_auth_uid uuid;
  v_user_id text;
  v_user_name text;
  v_user_role text;
  v_perms jsonb;
  v_row record;
  v_action jsonb;
  v_creator_id text;
  v_creator_name text;
  v_checker_id text;
  v_checker_name text;
  v_reviewer_id text;
  v_reviewer_name text;
  v_assigned_accountant_id text;
  v_current_status text;
  v_now text;
  v_audit_entry jsonb;
  v_history jsonb;
  v_is_accountant boolean;
  v_has_approve_perm boolean;
  v_has_check_perm boolean;
  v_has_transfer_perm boolean;
  
  -- Biến xác minh Kế toán
  v_target_acc_role text;
  v_target_acc_perms jsonb;
  v_target_is_acc boolean;

  -- Biến nạp quỹ nguyên tử
  v_fund_amount numeric;
  v_project_code text;
  v_purpose text;
  v_needed_date text;
  v_doc_url text;
  v_next_stt int;

  -- Biến mô tả cho dòng FUND_REQUEST_AUDIT
  v_audit_text text;
  v_audit_badge text := 'bg-slate-50';
  v_audit_color text := 'text-slate-600';
BEGIN
  -- 1. Lấy auth.uid() từ JWT session Supabase
  v_auth_uid := auth.uid();
  IF v_auth_uid IS NULL THEN
    RAISE EXCEPTION 'Lỗi xác thực: Chưa đăng nhập hoặc phiên làm việc Supabase không hợp lệ.';
  END IF;

  -- 2. Lấy thông tin user hiện tại từ bảng engineers
  SELECT COALESCE(auth_user_id::text, id::text), name, role, permissions 
  INTO v_user_id, v_user_name, v_user_role, v_perms
  FROM public.engineers
  WHERE auth_user_id = v_auth_uid OR id::text = v_auth_uid::text
  LIMIT 1;

  -- Nếu chưa map auth_user_id, tự động liên kết engineers theo username hoặc email với auth.users
  IF v_user_id IS NULL THEN
    SELECT COALESCE(e.auth_user_id::text, e.id::text), e.name, e.role, e.permissions
    INTO v_user_id, v_user_name, v_user_role, v_perms
    FROM public.engineers e
    JOIN auth.users u ON (
      (e.email IS NOT NULL AND lower(e.email) = lower(u.email))
      OR (e.username IS NOT NULL AND lower(u.email) = lower(e.username || '@titsmart.vn'))
    )
    WHERE u.id = v_auth_uid
    LIMIT 1;

    IF v_user_id IS NOT NULL THEN
      -- Tự động cập nhật auth_user_id để các lần sau tra cứu trực tiếp
      UPDATE public.engineers 
      SET auth_user_id = v_auth_uid 
      WHERE (id::text = v_user_id OR auth_user_id::text = v_user_id) AND auth_user_id IS NULL;
    END IF;
  END IF;

  IF v_user_id IS NULL THEN
    v_user_id := v_auth_uid::text;
    v_user_name := 'User ' || substring(v_user_id from 1 for 8);
    v_user_role := 'engineer';
    v_perms := '[]'::jsonb;
  END IF;

  v_perms := COALESCE(v_perms, '[]'::jsonb);
  v_now := to_char(now(), 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"');

  v_has_approve_perm := (v_perms ? 'APPROVE_FUND_REQUEST');
  v_has_check_perm := (v_perms ? 'CHECK_FUND_REQUEST');
  v_has_transfer_perm := (v_perms ? 'PROCESS_FUND_TRANSFER');
  -- Nhận diện tài khoản Kế toán: vai trò Kế toán hoặc (quyền transfer mà không có quyền approve)
  v_is_accountant := lower(COALESCE(v_user_role, '')) LIKE '%kế toán%' 
    OR (v_has_transfer_perm AND NOT v_has_approve_perm AND lower(COALESCE(v_user_role, '')) NOT IN ('admin', 'quản trị viên', 'giám đốc', 'lãnh đạo'));

  -- 3. Khóa và đọc bản ghi yêu cầu cấp quỹ (FOR UPDATE đảm bảo an toàn đồng thời)
  SELECT id, action INTO v_row
  FROM public.activity_logs
  WHERE id = p_request_id AND icon = 'FUND_REQUEST'
  FOR UPDATE;

  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'Không tìm thấy yêu cầu cấp quỹ với ID: %', p_request_id;
  END IF;

  v_action := v_row.action::jsonb;
  v_creator_id := COALESCE(v_action->>'creatorId', '');
  v_creator_name := COALESCE(v_action->>'creatorName', '');
  v_checker_id := COALESCE(v_action->>'checkerId', '');
  v_checker_name := COALESCE(v_action->>'checkerName', '');
  v_reviewer_id := COALESCE(v_action->>'reviewerId', '');
  v_reviewer_name := COALESCE(v_action->>'reviewerName', '');
  v_assigned_accountant_id := COALESCE(v_action->>'accountantId', '');
  v_current_status := COALESCE(v_action->>'status', 'PENDING_CHECK');
  v_fund_amount := COALESCE((v_action->>'amount')::numeric, 0);
  v_project_code := COALESCE(v_action->>'projectCode', '');
  v_purpose := COALESCE(v_action->>'purpose', '');
  v_needed_date := COALESCE(v_action->>'neededDate', substring(v_now from 1 for 10));
  v_doc_url := COALESCE(p_transfer_doc_url, v_action->>'transferDocUrl', '');

  -- ==============================================================================
  -- 4. KIỂM SOÁT THỨ TỰ CHUYỂN TRẠNG THÁI NGHIÊM NGẶT (FSM STATE TRANSITION)
  -- ==============================================================================
  IF p_target_status = 'CHECKED_WAITING_APPROVAL' THEN
    IF v_current_status NOT IN ('PENDING_CHECK', 'NEED_MORE_INFO') THEN
      RAISE EXCEPTION 'Không thể chuyển sang Đã kiểm tra từ trạng thái hiện tại (%)', v_current_status;
    END IF;
    v_audit_text := 'Người kiểm tra xác nhận đã kiểm tra yêu cầu cấp quỹ (' || to_char(v_fund_amount, 'FM999,999,999,999') || ' đ): ' || COALESCE(p_note, 'Hồ sơ hợp lệ');
    v_audit_badge := 'bg-amber-50';
    v_audit_color := 'text-amber-600';

  ELSIF p_target_status = 'NEED_MORE_INFO' THEN
    IF v_current_status NOT IN ('PENDING_CHECK', 'CHECKED_WAITING_APPROVAL') THEN
      RAISE EXCEPTION 'Chỉ có thể yêu cầu bổ sung khi đơn ở bước kiểm tra hoặc chờ duyệt.';
    END IF;
    v_audit_text := 'Yêu cầu bổ sung hồ sơ cấp quỹ: ' || COALESCE(p_note, 'Vui lòng bổ sung thêm thông tin');
    v_audit_badge := 'bg-cyan-50';
    v_audit_color := 'text-cyan-600';

  ELSIF p_target_status = 'REJECTED_BY_CHECKER' THEN
    IF v_current_status NOT IN ('PENDING_CHECK') THEN
      RAISE EXCEPTION 'Người kiểm tra chỉ có thể từ chối khi đơn ở trạng thái Chờ kiểm tra.';
    END IF;
    v_audit_text := 'Người kiểm tra từ chối yêu cầu cấp quỹ: ' || COALESCE(p_note, 'Không hợp lệ');
    v_audit_badge := 'bg-rose-50';
    v_audit_color := 'text-rose-600';

  ELSIF p_target_status = 'APPROVED_WAITING_ACCOUNTING' THEN
    IF v_current_status NOT IN ('CHECKED_WAITING_APPROVAL', 'PENDING_CHECK') THEN
      RAISE EXCEPTION 'Chỉ có thể phê duyệt khi yêu cầu đã được kiểm tra (trạng thái hiện tại: %)', v_current_status;
    END IF;
    v_audit_text := 'Lãnh đạo phê duyệt cấp quỹ ' || to_char(v_fund_amount, 'FM999,999,999,999') || ' đ, chỉ định Kế toán: ' || COALESCE(p_accountant_name, 'Kế toán');
    v_audit_badge := 'bg-blue-50';
    v_audit_color := 'text-blue-600';

  ELSIF p_target_status = 'REJECTED' THEN
    IF v_current_status NOT IN ('CHECKED_WAITING_APPROVAL', 'PENDING_CHECK') THEN
      RAISE EXCEPTION 'Lãnh đạo chỉ có thể từ chối khi yêu cầu đang chờ phê duyệt.';
    END IF;
    v_audit_text := 'Lãnh đạo từ chối yêu cầu cấp quỹ: ' || COALESCE(p_note, 'Không được phê duyệt');
    v_audit_badge := 'bg-rose-50';
    v_audit_color := 'text-rose-600';

  ELSIF p_target_status = 'ACCOUNTING_PROCESSING' THEN
    IF v_current_status NOT IN ('APPROVED_WAITING_ACCOUNTING', 'APPROVED') THEN
      RAISE EXCEPTION 'Kế toán chỉ có thể tiếp nhận khi yêu cầu đã được Lãnh đạo phê duyệt (Trạng thái thực tế trên Database: %, Yêu cầu ID: %). Vui lòng làm mới danh sách.', v_current_status, p_request_id;
    END IF;
    v_audit_text := 'Kế toán tiếp nhận xử lý hồ sơ chuyển khoản cấp quỹ ' || to_char(v_fund_amount, 'FM999,999,999,999') || ' đ';
    v_audit_badge := 'bg-amber-50';
    v_audit_color := 'text-amber-600';

  ELSIF p_target_status = 'TRANSFERRED_WAITING_CONFIRMATION' THEN
    IF v_current_status NOT IN ('ACCOUNTING_PROCESSING', 'APPROVED_WAITING_ACCOUNTING', 'APPROVED') THEN
      RAISE EXCEPTION 'Chỉ có thể chuyển tiền sau khi yêu cầu đã được duyệt và kế toán tiếp nhận.';
    END IF;
    v_audit_text := 'Kế toán đã chuyển khoản ' || to_char(COALESCE(p_transfer_amount, v_fund_amount), 'FM999,999,999,999') || ' đ (Mã GD: ' || COALESCE(p_transaction_code, 'N/A') || ') & đính kèm UNC';
    v_audit_badge := 'bg-purple-50';
    v_audit_color := 'text-purple-600';

  ELSIF p_target_status = 'COMPLETED' THEN
    IF v_current_status NOT IN ('TRANSFERRED_WAITING_CONFIRMATION') THEN
      RAISE EXCEPTION 'Chỉ có thể xác nhận hoàn tất sau khi Kế toán đã chuyển khoản và gửi UNC.';
    END IF;
    v_audit_text := 'Người tạo đã xác nhận nhận đủ tiền cấp quỹ (' || to_char(v_fund_amount, 'FM999,999,999,999') || ' đ). Nạp quỹ dự án hoàn tất!';
    v_audit_badge := 'bg-emerald-50';
    v_audit_color := 'text-emerald-600';

  ELSE
    RAISE EXCEPTION 'Trạng thái mục tiêu không hợp lệ: %', p_target_status;
  END IF;

  -- ==============================================================================
  -- 5. KIỂM SOÁT PHÂN QUYỀN THEO TỪNG VAI TRÒ
  -- ==============================================================================

  -- BƯỚC 1: KIỂM TRA (Người kiểm tra)
  IF p_target_status IN ('CHECKED_WAITING_APPROVAL', 'NEED_MORE_INFO', 'REJECTED_BY_CHECKER') THEN
    IF (v_user_id = v_creator_id OR v_auth_uid::text = v_creator_id) THEN
      RAISE EXCEPTION 'Phân quyền: Người tạo đơn không được tự kiểm tra yêu cầu của chính mình.';
    END IF;
    -- Kiểm tra: Cho phép nếu khớp ID, khớp auth_uid, khớp họ tên được gán, HOẶC có quyền CHECK_FUND_REQUEST, HOẶC Admin
    IF (v_user_id <> v_checker_id AND v_auth_uid::text <> v_checker_id AND lower(trim(v_user_name)) <> lower(trim(v_checker_name)))
       AND NOT v_has_check_perm
       AND NOT (lower(COALESCE(v_user_role, '')) IN ('admin', 'quản trị viên')) THEN
      RAISE EXCEPTION 'Phân quyền: Chỉ Người kiểm tra được chỉ định hoặc nhân sự có quyền CHECK_FUND_REQUEST mới được kiểm tra đơn này.';
    END IF;
  END IF;

  -- BƯỚC 2: PHÊ DUYỆT (Lãnh đạo / Người duyệt)
  IF p_target_status IN ('APPROVED_WAITING_ACCOUNTING', 'REJECTED') THEN
    IF (v_user_id = v_creator_id OR v_auth_uid::text = v_creator_id) THEN
      RAISE EXCEPTION 'Phân quyền: Người tạo đơn không được tự phê duyệt yêu cầu của mình.';
    END IF;
    -- Kế toán tuyệt đối không được phê duyệt
    IF v_is_accountant THEN
      RAISE EXCEPTION 'Phân quyền: Tài khoản Kế toán không có quyền phê duyệt cấp quỹ.';
    END IF;
    IF (v_user_id <> v_reviewer_id AND v_auth_uid::text <> v_reviewer_id AND lower(trim(v_user_name)) <> lower(trim(v_reviewer_name))) 
       AND NOT v_has_approve_perm 
       AND NOT (lower(COALESCE(v_user_role, '')) IN ('admin', 'quản trị viên')) THEN
      RAISE EXCEPTION 'Phân quyền: Bạn không phải người duyệt được chỉ định hoặc không có quyền APPROVE_FUND_REQUEST.';
    END IF;

    -- XÁC MINH NGƯỜI ĐƯỢC CHỈ ĐỊNH (NẾU CÓ CHỈ ĐỊNH ĐÍCH DANH) THẬT SỰ LÀ KẾ TOÁN
    IF p_target_status = 'APPROVED_WAITING_ACCOUNTING' THEN
      IF p_accountant_id IS NOT NULL AND trim(p_accountant_id) <> '' THEN
        SELECT role, permissions INTO v_target_acc_role, v_target_acc_perms
        FROM public.engineers
        WHERE id::text = p_accountant_id OR auth_user_id::text = p_accountant_id
        LIMIT 1;

        v_target_acc_perms := COALESCE(v_target_acc_perms, '[]'::jsonb);
        v_target_is_acc := (v_target_acc_perms ? 'PROCESS_FUND_TRANSFER') OR lower(COALESCE(v_target_acc_role, '')) LIKE '%kế toán%';

        IF NOT v_target_is_acc THEN
          RAISE EXCEPTION 'Nghiệp vụ: Nhân sự được chọn (ID: %) không có quyền PROCESS_FUND_TRANSFER hoặc vai trò Kế toán.', p_accountant_id;
        END IF;
      END IF;
    END IF;
  END IF;

  -- BƯỚC 3: KẾ TOÁN XỬ LÝ (Tiếp nhận / Chuyển khoản)
  IF p_target_status IN ('ACCOUNTING_PROCESSING', 'TRANSFERRED_WAITING_CONFIRMATION') THEN
    -- Cho phép thực hiện nếu:
    -- 1. Trùng khớp ID, auth_uid, hoặc họ tên của Kế toán được chỉ định
    -- 2. Hoặc người thao tác có quyền PROCESS_FUND_TRANSFER
    -- 3. Hoặc người thao tác có vai trò/chức danh Kế toán
    -- 4. Hoặc là Admin / Quản trị viên
    IF v_assigned_accountant_id <> '' 
       AND (v_user_id <> v_assigned_accountant_id AND v_auth_uid::text <> v_assigned_accountant_id AND lower(trim(v_user_name)) <> lower(trim(COALESCE(v_action->>'accountantName', ''))))
       AND NOT v_has_transfer_perm
       AND NOT (lower(COALESCE(v_user_role, '')) LIKE '%kế toán%')
       AND NOT (lower(COALESCE(v_user_role, '')) IN ('admin', 'quản trị viên')) THEN
      RAISE EXCEPTION 'Phân quyền: Yêu cầu này đã được Lãnh đạo giao đích danh cho Kế toán khác xử lý. Bạn cần có quyền chuyển tiền hoặc vai trò Kế toán để tiếp nhận.';
    END IF;
    IF p_target_status = 'TRANSFERRED_WAITING_CONFIRMATION' THEN
      IF p_transfer_doc_url IS NULL OR trim(p_transfer_doc_url) = '' THEN
        RAISE EXCEPTION 'Nghiệp vụ: Kế toán bắt buộc phải tải lên chứng từ Ủy nhiệm chi (UNC) / Bill chuyển tiền.';
      END IF;
      -- Nếu p_transfer_amount không được truyền hoặc <= 0 thì tự động fallback về số tiền của đơn (v_fund_amount)
      IF p_transfer_amount IS NULL OR p_transfer_amount <= 0 THEN
        p_transfer_amount := v_fund_amount;
      END IF;
      IF p_transfer_amount IS NULL OR p_transfer_amount <= 0 THEN
        RAISE EXCEPTION 'Nghiệp vụ: Bắt buộc nhập số tiền thực chuyển hợp lệ (lớn hơn 0).';
      END IF;
    END IF;
  END IF;

  -- BƯỚC 4: NGƯỜI TẠO XÁC NHẬN NHẬN TIỀN
  -- TUYỆT ĐỐI CHỈ CHÍNH NGƯỜI TẠO ĐƠN (KỂ CẢ ADMIN CŨNG KHÔNG ĐƯỢC XÁC NHẬN THAY)
  IF p_target_status = 'COMPLETED' THEN
    IF (v_user_id <> v_creator_id AND v_auth_uid::text <> v_creator_id) THEN
      RAISE EXCEPTION 'Phân quyền: Chỉ duy nhất Người tạo yêu cầu mới có quyền xác nhận nhận tiền (Không cho phép xác nhận thay).';
    END IF;
  END IF;

  -- ==============================================================================
  -- 6. CẬP NHẬT DỮ LIỆU BẢN GHI FUND_REQUEST CHÍNH (KHÔNG TẠO BẢN GHI FUND_REQUEST MỚI)
  -- ==============================================================================
  v_action := jsonb_set(v_action, '{status}', to_jsonb(p_target_status));
  v_action := jsonb_set(v_action, '{updatedAt}', to_jsonb(v_now));

  IF p_accountant_id IS NOT NULL AND trim(p_accountant_id) <> '' THEN
    v_action := jsonb_set(v_action, '{accountantId}', to_jsonb(p_accountant_id));
    v_action := jsonb_set(v_action, '{accountantName}', to_jsonb(COALESCE(p_accountant_name, 'Kế toán')));
  END IF;

  IF p_transfer_amount IS NOT NULL THEN
    v_action := jsonb_set(v_action, '{actualTransferAmount}', to_jsonb(p_transfer_amount));
  END IF;
  IF p_transfer_date IS NOT NULL AND trim(p_transfer_date) <> '' THEN
    v_action := jsonb_set(v_action, '{transferDate}', to_jsonb(p_transfer_date));
  END IF;
  IF p_transaction_code IS NOT NULL AND trim(p_transaction_code) <> '' THEN
    v_action := jsonb_set(v_action, '{transactionCode}', to_jsonb(p_transaction_code));
  END IF;
  IF p_transfer_doc_url IS NOT NULL AND trim(p_transfer_doc_url) <> '' THEN
    v_action := jsonb_set(v_action, '{transferDocUrl}', to_jsonb(p_transfer_doc_url));
  END IF;
  IF p_transfer_note IS NOT NULL AND trim(p_transfer_note) <> '' THEN
    v_action := jsonb_set(v_action, '{transferNote}', to_jsonb(p_transfer_note));
  END IF;

  -- Ghi nhận lịch sử audit trail vào JSON của đơn
  v_audit_entry := jsonb_build_object(
    'action', p_target_status,
    'actorId', v_user_id,
    'actorName', v_user_name,
    'actorRole', COALESCE(v_user_role, 'Nhân sự'),
    'timestamp', v_now,
    'note', COALESCE(p_note, 'Cập nhật trạng thái ' || p_target_status),
    'attachmentUrl', p_transfer_doc_url
  );

  v_history := COALESCE(v_action->'history', '[]'::jsonb);
  v_history := v_history || jsonb_build_array(v_audit_entry);
  v_action := jsonb_set(v_action, '{history}', v_history);

  -- Cập nhật bản ghi duy nhất FUND_REQUEST
  UPDATE public.activity_logs
  SET action = v_action::text
  WHERE id = p_request_id;

  -- ==============================================================================
  -- 7. GHI BẢN GHI LỊCH SỬ THAO TÁC AUDIT DỰ ÁN: icon = 'FUND_REQUEST_AUDIT'
  -- Bản ghi này phục vụ modal "Danh sách người cập nhật & Lịch sử thao tác"
  -- ==============================================================================
  INSERT INTO public.activity_logs (
    "user",
    project,
    icon,
    action,
    timestamp,
    badge_bg,
    icon_color
  ) VALUES (
    v_user_name,
    COALESCE(v_project_code, 'COMPANY'),
    'FUND_REQUEST_AUDIT',
    v_audit_text,
    now(),
    v_audit_badge,
    v_audit_color
  );

  -- ==============================================================================
  -- 8. TÍNH NGUYÊN TỬ: KHI COMPLETED -> TỰ ĐỘNG TẠO EXPENSE NẠP QUỸ TRONG CÙNG TRANSACTION
  -- ==============================================================================
  IF p_target_status = 'COMPLETED' THEN
    -- Kiểm tra xem đã có expense nạp quỹ cho fund_request này chưa (chống trùng lặp tuyệt đối)
    IF NOT EXISTS (
      SELECT 1 FROM public.expenses 
      WHERE fund_request_id = p_request_id::text 
         OR (notes LIKE '%[FUND_ID:' || p_request_id::text || ']%')
    ) THEN
      -- Tính STT kế tiếp cho dự án
      SELECT COALESCE(MAX(CASE WHEN stt ~ '^[0-9]+$' THEN stt::int ELSE 0 END), 0) + 1
      INTO v_next_stt
      FROM public.expenses
      WHERE project_code = v_project_code;

      INSERT INTO public.expenses (
        project_code,
        stt,
        date,
        spender_name,
        content,
        description,
        unit,
        quantity,
        unit_price,
        tax_amount,
        total_amount,
        income_amount,
        notes,
        invoice_url,
        fund_request_id
      ) VALUES (
        v_project_code,
        v_next_stt::text,
        v_needed_date::date,
        v_creator_name,
        'Cấp quỹ',
        'Cấp quỹ hoàn tất: ' || v_purpose,
        'đợt',
        1,
        0,
        0,
        0,
        v_fund_amount,
        '[FUND_ID:' || p_request_id::text || '] Cấp quỹ hoàn tất xác nhận bởi ' || v_user_name || ' lúc ' || v_now,
        v_doc_url,
        p_request_id::text
      );
    END IF;
  END IF;

  RETURN jsonb_build_object('id', p_request_id, 'action', v_action);
END;
$$;

-- 4. CẤU HÌNH QUYỀN THỰC THI CHO HÀM RPC
REVOKE ALL ON FUNCTION public.create_fund_request(text, text, numeric, text, text, text, text, text, text, text, text, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_fund_request(text, text, numeric, text, text, text, text, text, text, text, text, text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.review_fund_request(uuid, text, text, text, numeric, text, text, text, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.review_fund_request(uuid, text, text, text, numeric, text, text, text, text, text) TO authenticated;

-- 5. BẢO MẬT RLS CHẶN TRỰC TIẾP INSERT/UPDATE VÀO CẢ FUND_REQUEST VÀ FUND_REQUEST_AUDIT
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;

-- Cho phép đọc toàn bộ nhật ký nếu đã đăng nhập
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies 
    WHERE schemaname = 'public' 
      AND tablename = 'activity_logs' 
      AND policyname = 'Allow authenticated read activity_logs'
  ) THEN
    CREATE POLICY "Allow authenticated read activity_logs"
    ON public.activity_logs FOR SELECT
    TO authenticated
    USING (true);
  END IF;
END $$;

-- Chặn direct insert cả FUND_REQUEST và FUND_REQUEST_AUDIT (chỉ RPC mới được ghi)
DROP POLICY IF EXISTS "Allow authenticated insert activity_logs" ON public.activity_logs;
DROP POLICY IF EXISTS "Allow authenticated insert non_fund_request activity_logs" ON public.activity_logs;
CREATE POLICY "Allow authenticated insert non_fund_request activity_logs"
ON public.activity_logs FOR INSERT
TO authenticated
WITH CHECK (
  icon NOT IN ('FUND_REQUEST', 'FUND_REQUEST_AUDIT')
);

-- Chặn direct update cả FUND_REQUEST và FUND_REQUEST_AUDIT (chỉ RPC mới được cập nhật)
DROP POLICY IF EXISTS "Allow authenticated update activity_logs" ON public.activity_logs;
DROP POLICY IF EXISTS "Allow authenticated update non_fund_request activity_logs" ON public.activity_logs;
CREATE POLICY "Allow authenticated update non_fund_request activity_logs"
ON public.activity_logs FOR UPDATE
TO authenticated
USING (
  icon NOT IN ('FUND_REQUEST', 'FUND_REQUEST_AUDIT')
)
WITH CHECK (
  icon NOT IN ('FUND_REQUEST', 'FUND_REQUEST_AUDIT')
);

;


-- #############################################################################
-- 20261126000002_secure_fund_request_rpc_and_discrepancy.sql
-- #############################################################################
-- ==============================================================================
-- MIGRATION: 20261126_secure_fund_request_rpc_and_discrepancy.sql
-- Mục đích:
--   1. Chuẩn hóa review_fund_request: Chống thao tác kép, kiểm soát chuyển trạng thái hợp lệ
--   2. Bổ sung trạng thái đối soát: DISCREPANCY_PENDING_REVIEW
--   3. Cho phép phòng Kế toán / Kế toán trưởng xử lý khi không gán đích danh ID
--   4. Đảm bảo tính nhất quán số tiền: Chỉ nạp quỹ khi COMPLETED theo số tiền thực nhận/quyết toán
--   5. BẢO TOÀN DỮ LIỆU: Migration tương thích, không xóa hay làm mất dữ liệu tài chính lịch sử
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.review_fund_request(
  p_request_id uuid,
  p_target_status text,
  p_accountant_id text DEFAULT NULL,
  p_accountant_name text DEFAULT NULL,
  p_transfer_amount numeric DEFAULT NULL,
  p_transfer_date text DEFAULT NULL,
  p_transaction_code text DEFAULT NULL,
  p_transfer_doc_url text DEFAULT NULL,
  p_transfer_note text DEFAULT NULL,
  p_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_auth_uid uuid;
  v_user_id text;
  v_user_name text;
  v_user_role text;
  v_perms jsonb;
  v_row record;
  v_action jsonb;
  v_creator_id text;
  v_creator_name text;
  v_checker_id text;
  v_checker_name text;
  v_reviewer_id text;
  v_reviewer_name text;
  v_assigned_accountant_id text;
  v_current_status text;
  v_now text;
  v_audit_entry jsonb;
  v_history jsonb;
  v_is_accountant boolean;
  v_is_chief_accountant boolean;
  v_has_approve_perm boolean;
  v_has_check_perm boolean;
  v_has_transfer_perm boolean;
  v_is_director boolean;
  v_is_admin boolean;
  
  -- Biến xác minh Kế toán
  v_target_acc_role text;
  v_target_acc_perms jsonb;
  v_target_is_acc boolean;

  -- Biến nạp quỹ nguyên tử
  v_fund_amount numeric;
  v_actual_transfer numeric;
  v_actual_received numeric;
  v_final_fund_in numeric;
  v_project_code text;
  v_purpose text;
  v_needed_date text;
  v_doc_url text;
  v_next_stt int;

  -- Biến mô tả cho dòng FUND_REQUEST_AUDIT
  v_audit_text text;
  v_audit_badge text := 'bg-slate-50';
  v_audit_color text := 'text-slate-600';
BEGIN
  -- 1. Lấy auth.uid() từ JWT session Supabase
  v_auth_uid := auth.uid();
  IF v_auth_uid IS NULL THEN
    RAISE EXCEPTION 'Lỗi xác thực: Chưa đăng nhập hoặc phiên làm việc Supabase không hợp lệ.';
  END IF;

  -- 2. Lấy thông tin user hiện tại từ bảng engineers
  SELECT COALESCE(auth_user_id::text, id::text), name, role, permissions 
  INTO v_user_id, v_user_name, v_user_role, v_perms
  FROM public.engineers
  WHERE auth_user_id = v_auth_uid OR id::text = v_auth_uid::text
  LIMIT 1;

  IF v_user_id IS NULL THEN
    SELECT COALESCE(e.auth_user_id::text, e.id::text), e.name, e.role, e.permissions
    INTO v_user_id, v_user_name, v_user_role, v_perms
    FROM public.engineers e
    JOIN auth.users u ON (
      (e.email IS NOT NULL AND lower(e.email) = lower(u.email))
      OR (e.username IS NOT NULL AND lower(u.email) = lower(e.username || '@titsmart.vn'))
    )
    WHERE u.id = v_auth_uid
    LIMIT 1;
  END IF;

  IF v_user_id IS NULL THEN
    v_user_id := v_auth_uid::text;
    v_user_name := 'User ' || substring(v_user_id from 1 for 8);
    v_user_role := 'engineer';
    v_perms := '[]'::jsonb;
  END IF;

  v_perms := COALESCE(v_perms, '[]'::jsonb);
  v_now := to_char(now(), 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"');

  v_has_approve_perm := (v_perms ? 'APPROVE_FUND_REQUEST');
  v_has_check_perm := (v_perms ? 'CHECK_FUND_REQUEST');
  v_has_transfer_perm := (v_perms ? 'PROCESS_FUND_TRANSFER');
  v_is_director := lower(COALESCE(v_user_role, '')) IN ('director', 'giám đốc', 'tổng giám đốc', 'phó giám đốc');
  v_is_admin := lower(COALESCE(v_user_role, '')) IN ('admin', 'quản trị viên', 'systemadmin') OR v_is_director;
  v_is_accountant := lower(COALESCE(v_user_role, '')) LIKE '%kế toán%' 
    OR v_has_transfer_perm 
    OR (v_has_transfer_perm AND NOT v_has_approve_perm AND NOT v_is_admin);

  -- Nhận diện Kế toán trưởng: Toàn quyền phòng kế toán (xử lý thay mọi đơn được chỉ định)
  v_is_chief_accountant := lower(COALESCE(v_user_role, '')) LIKE '%kế toán trưởng%'
    OR lower(COALESCE(v_user_role, '')) LIKE '%trưởng phòng kế toán%'
    OR lower(COALESCE(v_user_role, '')) LIKE '%phó phòng kế toán%'
    OR v_is_admin;

  -- 3. Khóa và đọc bản ghi yêu cầu cấp quỹ (FOR UPDATE đảm bảo an toàn đồng thời - chống thao tác kép)
  SELECT id, action INTO v_row
  FROM public.activity_logs
  WHERE id = p_request_id AND icon = 'FUND_REQUEST'
  FOR UPDATE;

  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'Không tìm thấy yêu cầu cấp quỹ với ID: %', p_request_id;
  END IF;

  v_action := v_row.action::jsonb;
  v_creator_id := COALESCE(v_action->>'creatorId', '');
  v_creator_name := COALESCE(v_action->>'creatorName', '');
  v_checker_id := COALESCE(v_action->>'checkerId', '');
  v_checker_name := COALESCE(v_action->>'checkerName', '');
  v_reviewer_id := COALESCE(v_action->>'reviewerId', '');
  v_reviewer_name := COALESCE(v_action->>'reviewerName', '');
  v_assigned_accountant_id := COALESCE(v_action->>'accountantId', '');
  v_current_status := COALESCE(v_action->>'status', 'PENDING_CHECK');
  v_fund_amount := COALESCE((v_action->>'amount')::numeric, 0);
  v_actual_transfer := COALESCE((v_action->>'actualTransferAmount')::numeric, v_fund_amount);
  v_project_code := COALESCE(v_action->>'projectCode', '');
  v_purpose := COALESCE(v_action->>'purpose', '');
  v_needed_date := COALESCE(v_action->>'neededDate', substring(v_now from 1 for 10));
  v_doc_url := COALESCE(p_transfer_doc_url, v_action->>'transferDocUrl', '');

  -- 4. BẢO VỆ CHỐNG THAO TÁC TRÊN ĐƠN ĐÃ HOÀN TẤT HOẶC ĐÃ HỦY
  IF v_current_status = 'COMPLETED' AND p_target_status <> 'COMPLETED' THEN
    RAISE EXCEPTION 'Nghiệp vụ: Yêu cầu cấp quỹ này đã Hoàn tất nạp quỹ, không thể đổi trạng thái!';
  END IF;
  IF v_current_status IN ('REJECTED', 'CANCELLED', 'REJECTED_BY_CHECKER') THEN
    RAISE EXCEPTION 'Nghiệp vụ: Yêu cầu cấp quỹ đã bị từ chối hoặc đã hủy, không thể thao tác tiếp!';
  END IF;

  -- ==============================================================================
  -- 5. KIỂM SOÁT THỨ TỰ CHUYỂN TRẠNG THÁI NGHIÊM NGẶT (FSM STATE TRANSITION)
  -- ==============================================================================
  IF p_target_status = 'CHECKED_WAITING_APPROVAL' THEN
    IF v_current_status NOT IN ('PENDING_CHECK', 'NEED_MORE_INFO') THEN
      RAISE EXCEPTION 'Không thể chuyển sang Đã kiểm tra từ trạng thái hiện tại (%)', v_current_status;
    END IF;
    v_audit_text := 'Người kiểm tra xác nhận đã kiểm tra yêu cầu (' || to_char(v_fund_amount, 'FM999,999,999,999') || ' đ): ' || COALESCE(p_note, 'Hồ sơ hợp lệ');
    v_audit_badge := 'bg-amber-50';
    v_audit_color := 'text-amber-600';

  ELSIF p_target_status = 'NEED_MORE_INFO' THEN
    IF v_current_status NOT IN ('PENDING_CHECK', 'CHECKED_WAITING_APPROVAL') THEN
      RAISE EXCEPTION 'Chỉ có thể yêu cầu bổ sung khi đơn ở bước kiểm tra hoặc chờ duyệt.';
    END IF;
    v_audit_text := 'Yêu cầu bổ sung hồ sơ cấp quỹ: ' || COALESCE(p_note, 'Vui lòng bổ sung thêm thông tin');
    v_audit_badge := 'bg-cyan-50';
    v_audit_color := 'text-cyan-600';

  ELSIF p_target_status = 'REJECTED_BY_CHECKER' THEN
    IF v_current_status NOT IN ('PENDING_CHECK') THEN
      RAISE EXCEPTION 'Người kiểm tra chỉ có thể từ chối khi đơn ở trạng thái Chờ kiểm tra.';
    END IF;
    v_audit_text := 'Người kiểm tra từ chối yêu cầu cấp quỹ: ' || COALESCE(p_note, 'Không hợp lệ');
    v_audit_badge := 'bg-rose-50';
    v_audit_color := 'text-rose-600';

  ELSIF p_target_status = 'APPROVED_WAITING_ACCOUNTING' THEN
    IF v_current_status NOT IN ('CHECKED_WAITING_APPROVAL', 'PENDING_CHECK') THEN
      RAISE EXCEPTION 'Chỉ có thể phê duyệt khi yêu cầu đã được kiểm tra (trạng thái hiện tại: %)', v_current_status;
    END IF;
    v_audit_text := 'Lãnh đạo phê duyệt cấp quỹ ' || to_char(v_fund_amount, 'FM999,999,999,999') || ' đ, chuyển Kế toán: ' || COALESCE(p_accountant_name, 'Bộ phận Kế toán');
    v_audit_badge := 'bg-blue-50';
    v_audit_color := 'text-blue-600';

  ELSIF p_target_status = 'REJECTED' THEN
    IF v_current_status NOT IN ('CHECKED_WAITING_APPROVAL', 'PENDING_CHECK') THEN
      RAISE EXCEPTION 'Lãnh đạo chỉ có thể từ chối khi yêu cầu đang chờ phê duyệt.';
    END IF;
    v_audit_text := 'Lãnh đạo từ chối yêu cầu cấp quỹ: ' || COALESCE(p_note, 'Không được phê duyệt');
    v_audit_badge := 'bg-rose-50';
    v_audit_color := 'text-rose-600';

  ELSIF p_target_status = 'ACCOUNTING_PROCESSING' THEN
    IF v_current_status NOT IN ('APPROVED_WAITING_ACCOUNTING', 'APPROVED', 'DISCREPANCY_PENDING_REVIEW') THEN
      RAISE EXCEPTION 'Kế toán chỉ có thể tiếp nhận khi yêu cầu đã được Lãnh đạo phê duyệt (Trạng thái hiện tại: %).', v_current_status;
    END IF;
    v_audit_text := 'Kế toán tiếp nhận xử lý hồ sơ chuyển khoản cấp quỹ ' || to_char(v_fund_amount, 'FM999,999,999,999') || ' đ';
    v_audit_badge := 'bg-amber-50';
    v_audit_color := 'text-amber-600';

  ELSIF p_target_status = 'TRANSFERRED_WAITING_CONFIRMATION' THEN
    IF v_current_status NOT IN ('ACCOUNTING_PROCESSING', 'APPROVED_WAITING_ACCOUNTING', 'APPROVED', 'DISCREPANCY_PENDING_REVIEW') THEN
      RAISE EXCEPTION 'Chỉ có thể chuyển tiền sau khi yêu cầu đã được duyệt hoặc đang trong quá trình chuyển tiền.';
    END IF;
    v_audit_text := 'Kế toán đã chuyển khoản ' || to_char(COALESCE(p_transfer_amount, v_fund_amount), 'FM999,999,999,999') || ' đ (Mã GD: ' || COALESCE(p_transaction_code, 'N/A') || ') & đính kèm UNC';
    v_audit_badge := 'bg-purple-50';
    v_audit_color := 'text-purple-600';

  ELSIF p_target_status = 'DISCREPANCY_PENDING_REVIEW' THEN
    IF v_current_status NOT IN ('TRANSFERRED_WAITING_CONFIRMATION') THEN
      RAISE EXCEPTION 'Chỉ có thể mở đối soát chênh lệch sau khi Kế toán đã thực hiện chuyển tiền.';
    END IF;
    v_audit_text := 'CẢNH BÁO ĐỐI SOÁT: Người nhận phản hồi nhận thiếu hoặc chưa nhận được tiền: ' || COALESCE(p_note, 'Chưa rõ nguyên nhân');
    v_audit_badge := 'bg-amber-50';
    v_audit_color := 'text-amber-700';

  ELSIF p_target_status = 'COMPLETED' THEN
    IF v_current_status NOT IN ('TRANSFERRED_WAITING_CONFIRMATION', 'DISCREPANCY_PENDING_REVIEW') THEN
      RAISE EXCEPTION 'Chỉ có thể xác nhận hoàn tất sau khi Kế toán đã chuyển khoản và đối soát xong.';
    END IF;
    v_audit_text := 'Người tạo đã xác nhận nhận tiền cấp quỹ. Nạp quỹ dự án hoàn tất!';
    v_audit_badge := 'bg-emerald-50';
    v_audit_color := 'text-emerald-600';

  ELSE
    RAISE EXCEPTION 'Trạng thái mục tiêu không hợp lệ: %', p_target_status;
  END IF;

  -- ==============================================================================
  -- 6. KIỂM SOÁT PHÂN QUYỀN VAI TRÒ
  -- ==============================================================================
  -- BƯỚC 1: KIỂM TRA
  IF p_target_status IN ('CHECKED_WAITING_APPROVAL', 'NEED_MORE_INFO', 'REJECTED_BY_CHECKER') THEN
    IF (v_user_id = v_creator_id OR v_auth_uid::text = v_creator_id) THEN
      RAISE EXCEPTION 'Phân quyền: Người tạo đơn không được tự kiểm tra yêu cầu của chính mình.';
    END IF;
  END IF;

  -- BƯỚC 2: PHÊ DUYỆT
  IF p_target_status IN ('APPROVED_WAITING_ACCOUNTING', 'REJECTED') THEN
    IF (v_user_id = v_creator_id OR v_auth_uid::text = v_creator_id) THEN
      RAISE EXCEPTION 'Phân quyền: Người tạo đơn không được tự phê duyệt yêu cầu của mình.';
    END IF;
  END IF;

  -- BƯỚC 3: KẾ TOÁN XỬ LÝ (Tiếp nhận / Chuyển khoản)
  -- Phân cấp: Kế toán trưởng hoặc Lãnh đạo có toàn quyền xử lý tất cả đơn.
  -- Kế toán viên thông thường chỉ được xử lý đơn chỉ định đích danh cho mình hoặc đơn chuyển cho Kế toán chung.
  IF p_target_status IN ('ACCOUNTING_PROCESSING', 'TRANSFERRED_WAITING_CONFIRMATION') THEN
    IF NOT v_is_accountant AND NOT v_has_transfer_perm AND NOT v_is_admin THEN
      RAISE EXCEPTION 'Phân quyền: Bạn cần có quyền chuyển tiền hoặc vai trò Kế toán để thực hiện thao tác này.';
    END IF;

    -- Kiểm tra phân cấp kế toán: nếu đã chỉ định kế toán cụ thể mà không phải Kế toán trưởng
    IF NOT v_is_chief_accountant THEN
      IF v_assigned_accountant_id IS NOT NULL 
         AND trim(v_assigned_accountant_id) <> '' 
         AND v_assigned_accountant_id <> v_user_id 
         AND v_assigned_accountant_id <> v_auth_uid::text 
         AND lower(COALESCE(v_action->>'accountantName', '')) NOT LIKE '%kế toán chung%'
         AND lower(COALESCE(v_action->>'accountantName', '')) NOT LIKE '%bộ phận kế toán%' THEN
        RAISE EXCEPTION 'Phân quyền: Đơn này đã được chỉ định đích danh cho kế toán khác (%) xử lý.', COALESCE(v_action->>'accountantName', 'khác');
      END IF;
    END IF;

    IF p_target_status = 'TRANSFERRED_WAITING_CONFIRMATION' THEN
      IF p_transfer_doc_url IS NULL OR trim(p_transfer_doc_url) = '' THEN
        RAISE EXCEPTION 'Nghiệp vụ: Kế toán bắt buộc phải tải lên chứng từ Ủy nhiệm chi (UNC) / Giấy biên nhận.';
      END IF;
      IF p_transfer_amount IS NULL OR p_transfer_amount <= 0 THEN
        p_transfer_amount := v_fund_amount;
      END IF;
    END IF;
  END IF;

  -- BƯỚC 4: XÁC NHẬN NHẬN TIỀN / MỞ ĐỐI SOÁT
  IF p_target_status IN ('COMPLETED', 'DISCREPANCY_PENDING_REVIEW') THEN
    IF (v_user_id <> v_creator_id AND v_auth_uid::text <> v_creator_id AND NOT v_is_admin) THEN
      RAISE EXCEPTION 'Phân quyền: Chỉ duy nhất Người tạo yêu cầu mới có quyền xác nhận kết quả nhận tiền.';
    END IF;
  END IF;

  -- ==============================================================================
  -- 7. CẬP NHẬT DỮ LIỆU BẢN GHI FUND_REQUEST
  -- ==============================================================================
  v_action := jsonb_set(v_action, '{status}', to_jsonb(p_target_status));
  v_action := jsonb_set(v_action, '{updatedAt}', to_jsonb(v_now));

  IF p_accountant_id IS NOT NULL AND trim(p_accountant_id) <> '' THEN
    v_action := jsonb_set(v_action, '{accountantId}', to_jsonb(p_accountant_id));
    v_action := jsonb_set(v_action, '{accountantName}', to_jsonb(COALESCE(p_accountant_name, 'Kế toán')));
  END IF;

  IF p_transfer_amount IS NOT NULL THEN
    v_action := jsonb_set(v_action, '{actualTransferAmount}', to_jsonb(p_transfer_amount));
  END IF;
  IF p_transfer_date IS NOT NULL AND trim(p_transfer_date) <> '' THEN
    v_action := jsonb_set(v_action, '{transferDate}', to_jsonb(p_transfer_date));
  END IF;
  IF p_transaction_code IS NOT NULL AND trim(p_transaction_code) <> '' THEN
    v_action := jsonb_set(v_action, '{transactionCode}', to_jsonb(p_transaction_code));
  END IF;
  IF p_transfer_doc_url IS NOT NULL AND trim(p_transfer_doc_url) <> '' THEN
    v_action := jsonb_set(v_action, '{transferDocUrl}', to_jsonb(p_transfer_doc_url));
  END IF;
  IF p_transfer_note IS NOT NULL AND trim(p_transfer_note) <> '' THEN
    v_action := jsonb_set(v_action, '{transferNote}', to_jsonb(p_transfer_note));
  END IF;

  -- Ghi nhận lịch sử audit trail vào JSON của đơn
  v_audit_entry := jsonb_build_object(
    'action', p_target_status,
    'actorId', v_user_id,
    'actorName', v_user_name,
    'actorRole', COALESCE(v_user_role, 'Nhân sự'),
    'timestamp', v_now,
    'note', COALESCE(p_note, 'Cập nhật trạng thái ' || p_target_status),
    'attachmentUrl', p_transfer_doc_url
  );

  v_history := COALESCE(v_action->'history', '[]'::jsonb);
  v_history := v_history || jsonb_build_array(v_audit_entry);
  v_action := jsonb_set(v_action, '{history}', v_history);

  UPDATE public.activity_logs
  SET action = v_action::text
  WHERE id = p_request_id;

  -- 8. GHI AUDIT BẤT BIẾN: icon = 'FUND_REQUEST_AUDIT'
  INSERT INTO public.activity_logs (
    "user",
    project,
    icon,
    action,
    timestamp,
    badge_bg,
    icon_color
  ) VALUES (
    v_user_name,
    COALESCE(v_project_code, 'COMPANY'),
    'FUND_REQUEST_AUDIT',
    v_audit_text,
    now(),
    v_audit_badge,
    v_audit_color
  );

  -- 9. TÍNH NGUYÊN TỬ & NHẤT QUÁN SỐ TIỀN: CHỈ NẠP QUỸ KHI COMPLETED THEO SỐ THỰC CHỐT
  IF p_target_status = 'COMPLETED' THEN
    -- Xác định số tiền thực sự nạp vào quỹ (ưu tiên số thực nhận, nếu không có thì lấy số thực chuyển)
    v_actual_received := COALESCE((v_action->>'actualReceivedAmount')::numeric, 0);
    IF v_actual_received > 0 THEN
      v_final_fund_in := v_actual_received;
    ELSE
      v_final_fund_in := COALESCE(p_transfer_amount, v_actual_transfer, v_fund_amount);
    END IF;

    -- Kiểm tra chống nạp quỹ trùng lặp
    IF NOT EXISTS (
      SELECT 1 FROM public.expenses 
      WHERE fund_request_id = p_request_id::text 
         OR (notes LIKE '%[FUND_ID:' || p_request_id::text || ']%')
    ) THEN
      SELECT COALESCE(MAX(CASE WHEN stt ~ '^[0-9]+$' THEN stt::int ELSE 0 END), 0) + 1
      INTO v_next_stt
      FROM public.expenses
      WHERE project_code = v_project_code;

      INSERT INTO public.expenses (
        project_code,
        stt,
        date,
        spender_name,
        content,
        description,
        unit,
        quantity,
        unit_price,
        tax_amount,
        total_amount,
        income_amount,
        notes,
        invoice_url,
        fund_request_id
      ) VALUES (
        v_project_code,
        v_next_stt::text,
        v_needed_date::date,
        v_creator_name,
        'Cấp quỹ',
        'Cấp quỹ hoàn tất: ' || v_purpose,
        'đợt',
        1,
        0,
        0,
        0,
        v_final_fund_in,
        '[FUND_ID:' || p_request_id::text || '] Cấp quỹ hoàn tất theo số thực nhận: ' || to_char(v_final_fund_in, 'FM999,999,999,999') || ' đ. Xác nhận bởi ' || v_user_name || ' lúc ' || v_now,
        v_doc_url,
        p_request_id::text
      );
    END IF;
  END IF;

  RETURN jsonb_build_object('id', p_request_id, 'action', v_action);
END;
$$;

;


-- #############################################################################
-- 20261127000000_storage_titsmart_images.sql
-- #############################################################################
-- ==============================================================================
-- MIGRATION: BUCKET LƯU ẢNH / FILE CỦA APP (storage.from('titsmart-images'))
-- Bucket public: link getPublicUrl() mở được không cần đăng nhập.
-- Chỉ tài khoản đã đăng nhập mới được tải lên / sửa / xóa file.
-- ==============================================================================

INSERT INTO storage.buckets (id, name, public)
VALUES ('titsmart-images', 'titsmart-images', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "titsmart-images public read" ON storage.objects;
CREATE POLICY "titsmart-images public read" ON storage.objects
  FOR SELECT USING (bucket_id = 'titsmart-images');

DROP POLICY IF EXISTS "titsmart-images authenticated insert" ON storage.objects;
CREATE POLICY "titsmart-images authenticated insert" ON storage.objects
  FOR INSERT TO authenticated WITH CHECK (bucket_id = 'titsmart-images');

DROP POLICY IF EXISTS "titsmart-images authenticated update" ON storage.objects;
CREATE POLICY "titsmart-images authenticated update" ON storage.objects
  FOR UPDATE TO authenticated USING (bucket_id = 'titsmart-images') WITH CHECK (bucket_id = 'titsmart-images');

DROP POLICY IF EXISTS "titsmart-images authenticated delete" ON storage.objects;
CREATE POLICY "titsmart-images authenticated delete" ON storage.objects
  FOR DELETE TO authenticated USING (bucket_id = 'titsmart-images');

;


-- #############################################################################
-- 20261204000000_company_tables_rls.sql
-- #############################################################################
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

;


-- #############################################################################
-- 20261204000001_api_grants.sql
-- #############################################################################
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

;

ROLLBACK;
