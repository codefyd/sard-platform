-- ============================================================
-- drop_all.sql -- امسح كل شيء ثم شغّل schema من جديد
-- Supabase Dashboard → SQL Editor → شغّل هذا أولاً
-- ============================================================

-- حذف الجداول (الترتيب مهم بسبب foreign keys)
drop table if exists lookup_logs    cascade;
drop table if exists attendance     cascade;
drop table if exists records        cascade;
drop table if exists import_jobs    cascade;
drop table if exists invite_links   cascade;
drop table if exists students       cascade;
drop table if exists sessions       cascade;
drop table if exists platform_settings cascade;
drop table if exists users          cascade;
drop table if exists organizations  cascade;

-- حذف الـ views
drop view if exists vw_session_summary       cascade;
drop view if exists vw_students_with_attendance cascade;

-- حذف الـ functions
drop function if exists current_user_data()        cascade;
drop function if exists get_session_init(uuid)     cascade;
drop function if exists validate_invite(text)      cascade;
drop function if exists lookup_student(text, uuid) cascade;
drop function if exists set_updated_at()           cascade;
drop function if exists increment_invite_uses()    cascade;

-- حذف الـ enums
drop type if exists org_status      cascade;
drop type if exists org_plan        cascade;
drop type if exists session_status  cascade;
drop type if exists user_role       cascade;
drop type if exists invite_role     cascade;
drop type if exists attendance_status cascade;
drop type if exists import_source   cascade;
drop type if exists import_status   cascade;

-- تأكيد
select 'تم الحذف بنجاح ✅ -- شغّل schema.sql الآن' as result;
