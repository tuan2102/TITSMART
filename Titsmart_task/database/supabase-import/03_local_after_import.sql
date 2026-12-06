-- =============================================================================
-- BƯỚC 3 (CHỈ DÙNG CHO SUPABASE LOCAL) - CHẠY SAU 02_import_csv.cjs
-- -----------------------------------------------------------------------------
-- Các migration gán company_id / phòng ban cho dữ liệu có sẵn lúc migration chạy,
-- nhưng lúc đó database local còn trống. File này làm lại các bước đó cho dữ liệu
-- vừa nạp từ CSV, rồi tạo tài khoản đăng nhập (auth.users) cho từng nhân sự:
--   email    = engineers.email, hoặc <username>@titsmart.vn nếu chưa có email
--   mật khẩu = engineers.password (mật khẩu đang lưu trong bảng nhân sự)
--
-- Cách chạy: dùng database\supabase-import\local-db-setup.ps1 (tự chạy cả 3 bước), hoặc tay:
--   docker cp database\supabase-import\03_local_after_import.sql supabase_db_titsmart-task:/tmp/03.sql
--   docker exec supabase_db_titsmart-task psql -U postgres -d postgres -v ON_ERROR_STOP=1 -f /tmp/03.sql
--
-- Chạy lại nhiều lần vẫn an toàn. KHÔNG chạy trên Supabase cloud (production).
-- =============================================================================

BEGIN;

-- 1. Gán toàn bộ dữ liệu chưa có công ty vào tenant mặc định TITSMART
DO $$
DECLARE
  t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'engineers', 'projects', 'tasks', 'material_plans', 'purchasing_plans', 'expenses',
    'labor_payrolls', 'materials', 'field_logs', 'document_tracks', 'activity_logs',
    'notifications', 'direct_messages', 'attendance_logs', 'inventory_transactions', 'issues'
  ]
  LOOP
    IF EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = t AND column_name = 'company_id'
    ) THEN
      EXECUTE format(
        'UPDATE public.%I SET company_id = %L WHERE company_id IS NULL',
        t, '00000000-0000-0000-0000-000000000001'
      );
    END IF;
  END LOOP;
END $$;

-- 2. Vai trò công ty / nền tảng (giống 20261116000000_setup_multi_tenant_saas.sql)
UPDATE public.engineers
SET platform_role = 'super_admin', company_role = 'company_admin'
WHERE username = 'admin' OR email = 'admin@titsmart.vn';

UPDATE public.engineers
SET company_role = CASE
    WHEN LOWER(role) LIKE '%giám đốc%' OR role = 'director' THEN 'director'
    WHEN LOWER(role) LIKE '%quản lý%' OR role = 'pm' THEN 'pm'
    WHEN LOWER(role) LIKE '%kỹ sư%' OR role = 'engineer' THEN 'engineer'
    WHEN LOWER(role) LIKE '%kế toán%' THEN 'accountant'
    ELSE 'staff'
END
WHERE company_role IS NULL;

-- 3. Nhân sự chưa có phòng ban -> "Chưa phân phòng" (giống migration departments)
UPDATE public.engineers e
SET department_id = d.id, department_code = d.code, department_name = d.name
FROM public.departments d
WHERE d.code = 'PB-UNASSIGNED' AND e.department_id IS NULL;

-- 4. Tạo tài khoản đăng nhập Supabase Auth cho từng nhân sự có username + mật khẩu
DO $$
DECLARE
  e RECORD;
  v_email TEXT;
  v_uid UUID;
  v_created INT := 0;
  v_updated INT := 0;
BEGIN
  FOR e IN
    SELECT id, username, name, email, password
    FROM public.engineers
    WHERE COALESCE(TRIM(username), '') <> '' AND COALESCE(password, '') <> ''
  LOOP
    v_email := LOWER(COALESCE(NULLIF(TRIM(e.email), ''), TRIM(e.username) || '@titsmart.vn'));
    SELECT id INTO v_uid FROM auth.users WHERE LOWER(email) = v_email LIMIT 1;

    IF v_uid IS NULL THEN
      v_uid := gen_random_uuid();
      INSERT INTO auth.users (
        instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
        confirmation_token, recovery_token, email_change_token_new, email_change
      ) VALUES (
        '00000000-0000-0000-0000-000000000000', v_uid, 'authenticated', 'authenticated',
        v_email, extensions.crypt(e.password, extensions.gen_salt('bf')), now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object('name', e.name, 'username', e.username),
        now(), now(), '', '', '', ''
      );
      INSERT INTO auth.identities (
        id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
      ) VALUES (
        gen_random_uuid(), v_uid, v_uid::text,
        jsonb_build_object('sub', v_uid::text, 'email', v_email, 'email_verified', true),
        'email', now(), now(), now()
      );
      v_created := v_created + 1;
    ELSE
      -- Đã có tài khoản: đồng bộ lại mật khẩu theo bảng nhân sự
      UPDATE auth.users
      SET encrypted_password = extensions.crypt(e.password, extensions.gen_salt('bf')),
          email_confirmed_at = COALESCE(email_confirmed_at, now()),
          updated_at = now()
      WHERE id = v_uid;
      v_updated := v_updated + 1;
    END IF;

    UPDATE public.engineers
    SET auth_user_id = v_uid, account_status = 'ACTIVE', last_synced_at = now(), sync_error = NULL
    WHERE id = e.id;
  END LOOP;

  RAISE NOTICE 'Tài khoản đăng nhập: tạo mới %, cập nhật %', v_created, v_updated;
END $$;

COMMIT;

NOTIFY pgrst, 'reload schema';

-- Kiểm tra nhanh
SELECT username, auth_user_id IS NOT NULL AS co_tai_khoan, company_role, department_name
FROM public.engineers
ORDER BY username;
