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
