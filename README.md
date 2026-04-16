# منصة السرد

منصة متعددة المجمعات لإدارة برامج تحفيظ القرآن الكريم.

## هيكل المشروع

```
sard-platform/
├── admin/index.html          لوحة تحكم المشرف العام
├── app/                      واجهة السرد للمسمعين
│   ├── index.html
│   └── 1.html ... 6.html
├── join/index.html           صفحة استقبال روابط الدعوة
├── register/index.html       تسجيل مجمع جديد
├── shared/
│   └── supabase-client.js   طبقة API المشتركة
└── supabase/
    ├── schema.sql            قاعدة البيانات
    └── seed.sql              بيانات تجريبية
```

## الإعداد

1. شغّل `supabase/schema.sql` في Supabase SQL Editor
2. ضع الـ UUID الخاص بك في آخر سطر كـ super_admin
3. فعّل GitHub Pages من `Settings → Pages → Branch: main`

## الروابط

| الصفحة | الرابط |
|--------|--------|
| تسجيل مجمع | `your-site.github.io/register/` |
| لوحة الإدارة | `your-site.github.io/admin/` |
| رابط دعوة | `your-site.github.io/join/TOKEN` |
