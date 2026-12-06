BEGIN;
-- =============================================================================
-- TẠO TÀI KHOẢN QUẢN TRỊ ĐẦU TIÊN CHO PROJECT SUPABASE MỚI (DATABASE TRỐNG)
-- -----------------------------------------------------------------------------
-- Chạy SAU khi đã đẩy bảng lên bằng "npx supabase db push".
--   1. Đổi mật khẩu ở dòng v_password bên dưới (ít nhất 6 ký tự).
--   2. Mở SQL Editor của project MỚI, dán toàn bộ file này, bấm Run.
-- Đăng nhập app bằng username "admin" (hoặc admin@titsmart.vn) + mật khẩu vừa đặt.
-- Chạy lại lần nữa = đặt lại mật khẩu cho admin. Không lưu mật khẩu dạng chữ thường.
-- =============================================================================
DO $$
DECLARE
  v_password TEXT := 'admin123';   -- <<< ĐỔI MẬT KHẨU Ở ĐÂY
  v_username TEXT := 'admin';
  v_email    TEXT := 'admin@titsmart.vn';
  v_name     TEXT := 'Quản trị viên';
  v_company  UUID := '00000000-0000-0000-0000-000000000001'; -- công ty TITSMART do migration tạo
  v_uid      UUID;
BEGIN
  -- So với chữ mẫu ghép từ 2 nửa, để thao tác "thay tất cả" chữ mẫu không làm hỏng dòng kiểm tra này
  IF v_password = 'DOI_MAT_KHAU' || '_O_DAY' OR length(v_password) < 6 THEN
    RAISE EXCEPTION 'Hãy đổi v_password thành mật khẩu của bạn (ít nhất 6 ký tự) rồi bấm Run lại.';
  END IF;
  IF to_regclass('public.engineers') IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.companies WHERE id = v_company) THEN
    RAISE EXCEPTION 'Project này chưa có bảng. Chạy "npx supabase db push" trước rồi mới chạy file này.';
  END IF;

  -- 1. Tài khoản đăng nhập Supabase Auth
  SELECT id INTO v_uid FROM auth.users WHERE lower(email) = v_email LIMIT 1;
  IF v_uid IS NULL THEN
    v_uid := gen_random_uuid();
    INSERT INTO auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change_token_new, email_change
    ) VALUES (
      '00000000-0000-0000-0000-000000000000', v_uid, 'authenticated', 'authenticated',
      v_email, extensions.crypt(v_password, extensions.gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('name', v_name, 'username', v_username),
      now(), now(), '', '', '', ''
    );
    INSERT INTO auth.identities (
      id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
    ) VALUES (
      gen_random_uuid(), v_uid, v_uid::text,
      jsonb_build_object('sub', v_uid::text, 'email', v_email, 'email_verified', true),
      'email', now(), now(), now()
    );
  ELSE
    UPDATE auth.users
    SET encrypted_password = extensions.crypt(v_password, extensions.gen_salt('bf')),
        email_confirmed_at = COALESCE(email_confirmed_at, now()),
        updated_at = now()
    WHERE id = v_uid;
  END IF;

  -- 2. Hồ sơ nhân sự (bảng engineers) gắn với tài khoản trên
  INSERT INTO public.engineers (
    username, name, title, role, email, company_id, platform_role, company_role,
    auth_user_id, account_status, is_active, department_id, department_code, department_name
  )
  SELECT v_username, v_name, 'Quản trị viên', 'Quản trị viên', v_email, v_company,
         'super_admin', 'company_admin', v_uid, 'ACTIVE', true, d.id, d.code, d.name
  FROM (SELECT 1) one
  LEFT JOIN public.departments d ON d.code = 'PB-UNASSIGNED'
  ON CONFLICT (username) DO UPDATE SET
    email = EXCLUDED.email,
    company_id = EXCLUDED.company_id,
    platform_role = EXCLUDED.platform_role,
    company_role = EXCLUDED.company_role,
    auth_user_id = EXCLUDED.auth_user_id,
    account_status = 'ACTIVE',
    is_active = true,
    is_locked = false;

  RAISE NOTICE 'Xong: đăng nhập bằng "%" hoặc "%"', v_username, v_email;
END $$;

SELECT username, name, email, platform_role, company_role, auth_user_id IS NOT NULL AS co_tai_khoan
FROM public.engineers WHERE username = 'admin';

ROLLBACK;
