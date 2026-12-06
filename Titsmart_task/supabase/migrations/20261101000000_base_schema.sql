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
