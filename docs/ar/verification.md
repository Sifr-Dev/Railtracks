<div dir="rtl" align="right">

[English](../verification.md) | **العربية**

# التحقق

تسجّل هذه الصفحة أوامر نُفّذت فعلًا وناتجًا أُنتج فعلًا. إنها لقطة، لا ضمانًا
دائمًا: أعد تشغيل الأوامر في نسختك.

## البيئة

| المكوّن | الإصدار |
| --- | --- |
| Ruby | 4.0.10 |
| Rails | 8.1.4.1 |
| SQLite | 3.54.1 (gem `sqlite3` 2.10.2) |
| PostgreSQL | 18.7 |
| المضيف | Linux x86_64 |

كان PostgreSQL عنقودًا محليًا داخل المشروع على المنفذ 55432 بمقبس Unix في
`.local/`، لا خدمة النظام. وكانت SQLite قاعدة بيانات ملفية. ونُفّذت الأوامر عبر
سلسلة أدوات `mise` الخاصة بالمشروع وغلاف قفل البناء؛ وحزمة Ruby وموطن gem خارج
`/tmp`.

## الترحيلات

### SQLite

أُنشئت قاعدة بيانات جديدة في مسار مؤقت كي لا يخفي مخطط سابق خطأ ترحيل:

```sh
RAILS_ENV=test \
RAILTRACKS_SQLITE_TEST_DATABASE="$TMPDIR/railtracks-verify.sqlite3" \
SCHEMA="$TMPDIR/sqlite_structure_new.sql" \
bin/rails db:create db:migrate
```

نُفّذت أربعة ترحيلات:

```text
== 20261125124839 CreateUsers: migrating ======================================
== 20261125124840 AddSubjectRefToUsers: migrating =============================
== 20261126001726 CreateNotes: migrating ======================================
== 20261126043500 CreateErasureReceipts: migrating ============================
-- execute("CREATE TRIGGER erasure_receipts_row_append_only ...")
-- execute("CREATE TRIGGER erasure_receipts_delete_guard ...")
== 20261126043500 CreateErasureReceipts: migrated (0.0012s) ===================
```

احتوى `schema_migrations` النسخ الأربع أعلاه بالضبط. وتطابق تفريغ SQLite المولّد
مع `db/sqlite_structure.sql` الملتزم به، عدا ترتيب الجداول وتعليقات التطبيق التي
تضيفها Rails.

### PostgreSQL

نُفّذ مسار الترحيل نفسه على قاعدة بيانات `railtracks_test` فارغة مع
`RAILTRACKS_DB_ADAPTER=postgresql` و`SCHEMA` موجّه إلى تفريغ مؤقت. ونُفّذت
الترحيلات الأربعة، بما فيها دالتا المشغّل، واحتوى `schema_migrations` على
النسخ الأربع نفسها. وكشف هذا التشغيل أيضًا `db/structure.sql` ملتزمًا به قديمًا:
كان يسجّل نسخة ترحيل بلا ملف وقيد `NOT NULL` مسمّى زائدًا. أُزيل الاثنان كي
يطابق التفريغ قاعدة بيانات مبنية من الترحيلات.

## الاختبارات

```sh
RAILS_ENV=test RAILTRACKS_DB_ADAPTER=sqlite3 bin/rails db:test:prepare test
```

التشغيل على SQLite:

```text
Running 54 tests in parallel using 16 processes

Finished in 0.304525s, 177.3255 runs/s, 666.6124 assertions/s.
54 runs, 203 assertions, 0 failures, 0 errors, 0 skips
```

التشغيل على PostgreSQL:

```text
Running 54 tests in parallel using 16 processes

Finished in 0.409950s, 131.7233 runs/s, 495.1821 assertions/s.
54 runs, 203 assertions, 0 failures, 0 errors, 0 skips
```

يطبع اختبار واحد تنبيه Minitest «Test is missing assertions»:

```text
Test is missing assertions: `test_the_plan_key_is_enforced_by_the_database,_not_only_by_Ruby`
```

يفحص ذلك الاختبار فهرسًا فريدًا في قاعدة البيانات عبر SQL خام ويرصد استثناء
`RecordNotUnique` من المشغّل. والفشل هو التأكيد؛ ولا يحسب Minitest فحصًا مرفوعًا
على نمط `assert_raises` عبر دالة مساعدة تأكيدًا في ذلك الملف. وهو ليس اختبارًا
متخطّى وليس نجاحًا صامتًا.

فحص الأسلوب:

```text
Inspecting 54 files
......................................................
54 files inspected, no offenses detected
```

فحص الأمان:

```text
Brakeman 8.1.1
Rails Version: 8.1.4.1
Errors: 0
Security Warnings: 0
No warnings found
```

## الحلقة الأساسية على قاعدة بيانات SQLite حقيقية

يحمّل السكربت `script/core_loop.rb` الملف `config/erasure.demo.yml`، ويبني خطة
لشخص جديد، وينفّذها، ويكتب الإيصال، ويثبت أن القيم الشخصية اختفت بينما بقي
الصف. وقد نُفّذ على قاعدة بيانات SQLite جديدة:

```sh
RAILTRACKS_SQLITE_DATABASE="$TMPDIR/railtracks-quickstart.sqlite3" \
bin/rails db:prepare

RAILTRACKS_SQLITE_DATABASE="$TMPDIR/railtracks-quickstart.sqlite3" \
bin/rails runner script/core_loop.rb
```

الناتج أدناه هو النص الحقيقي. طبعت `mise` تحذيرًا عن أذونات ملف قفلها على مستوى
المستخدم في كل أمر؛ وقد حُذفت ضوضاء الأداة تلك.

```text
Declaration
-----------
User.email  category=contact  action=pseudonymize  retention=30 days
User.name  category=contact  action=delete  retention=30 days
User.subject_ref  category=identifier  action=pseudonymize  retention=7 years
User.id  category=identifier  action=retain  retention=7 years
User.created_at  category=metadata  action=retain  retention=7 years
User.updated_at  category=metadata  action=retain  retention=7 years

Plan
----
User.email => pseudonymize (due 2026-07-31T17:42:51Z)
User.name => delete (due 2026-07-31T17:42:51Z)
User.subject_ref => pseudonymize (due 2026-07-31T17:42:51Z)
User.id => retain (due 2026-07-31T17:42:51Z)
User.created_at => retain (due 2026-07-31T17:42:51Z)
User.updated_at => retain (due 2026-07-31T17:42:51Z)
Plan frozen: true

Subject row before erasure
--------------------------
{
  "id": 1,
  "email": "person-dd484f26@example.test",
  "name": "Example Person",
  "created_at": "2025-02-18 17:42:51 UTC",
  "updated_at": "2025-02-18 17:42:51 UTC",
  "subject_ref": "demo-6a0d2c88ce41ed41"
}

Evidence record
---------------
{
  "id": 1,
  "subject_token": "railtracks:1bdca5bd751839c163e7c52ebcf3b70c581c8f2ede625b33fb60a878134b9467",
  "model": "User",
  "schema_fingerprint": "7a5fcd2865c54870cb50e0acb18d883b082b5b80d303799c09d21d8515ff2807",
  "idempotency_key": "demo-6fb5d69c2dceb44d",
  "actions": [
    {
      "column": "created_at",
      "action": "retained"
    },
    {
      "column": "email",
      "action": "pseudonymized"
    },
    {
      "column": "id",
      "action": "retained"
    },
    {
      "column": "name",
      "action": "deleted"
    },
    {
      "column": "subject_ref",
      "action": "pseudonymized"
    },
    {
      "column": "updated_at",
      "action": "retained"
    }
  ],
  "completed_at": "2025-02-18T17:42:51.553Z",
  "fingerprint": "3f24d5c07eee7780f95226d77c284559245a091c34f7bb3ee3805e54fc21f766",
  "signature": "a83fea836c7412881b941af32fba1103789a5f075eae0adfa95201d479853bd2"
}

Subject row after erasure
-------------------------
{
  "id": 1,
  "email": "erased-5ed85fb5651e5daf9a748b8ea9728fc960b49efe8c37e34086712088f78490f9",
  "name": null,
  "created_at": "2025-02-18 17:42:51 UTC",
  "updated_at": "2025-02-18 17:42:51 UTC",
  "subject_ref": "railtracks:1bdca5bd751839c163e7c52ebcf3b70c581c8f2ede625b33fb60a878134b9467"
}

Verification
------------
original email absent from the row         true
original name absent from the row          true
original email absent from the table       true
original name absent from the table        true
row id preserved                           true
created_at preserved                       true
retained columns unchanged                 true
receipt verifies against the secret        true
receipt is still stored                    true
evidence row count                         1
Core loop verified.
```

ما يثبته هذا النص:

- الخطة مجمّدة والإجراءات المُفصح عنها صريحة؛
- البريد والاسم الأصليان غائبان عن الصف وعن الجدول؛
- المفتاح الأساسي وطابعا الوقت المُحتفَظ بهما لم يتغيّرا؛
- الإيصال المخزّن يتحقق بالمفتاح السري المستخدم لإنشائه؛
- الإيصال يبقى بعد المحو، لأنه هو الدليل.

عرض JSON أعلاه يقتطع طابع وقت الإكمال إلى الميلي ثانية. أما القيمة المخزّنة
والحمولة الموقّعة فتستخدمان الميكروثانية؛ ويخفض `ReceiptStore` الوقت قبل التجزئة
كي لا يختلف الاثنان أبدًا.

## ما لا يغطيه التحقق

- **لا شهادة قانونية ولا شهادة امتثال.** تفحص الاختبارات سلوك الكود وقاعدة
  البيانات، لا ما إذا كان إفصاح يرضي قانونًا أو جهة تنظيمية.
- **لا محو للنسخ الاحتياطية أو المتماثلة أو نظام الملفات.** يغطي الإيصال الصفوف
  التي غيّرها هذا التطبيق. ولا يثبت أن نسخة احتياطية أو نسخة متماثلة أو لقطة أو
  ملف سجل كتابة مسبقة أو صفحة حرة أو نظام طرف ثالث لا يحوي نسخة.
- **لا تطهير على مستوى التخزين.** قد تحتفظ SQLite ببايتات قديمة في الصفحات
  الحرة أو في سجل كتابة مسبقة؛ وقد تحتفظ PostgreSQL بنسخ الصفوف القديمة حتى
  التفريغ. ويثبت العرض التجريبي أن الصف الحالي لم يعد يعيد القيمة عبر SQL، لا أن
  كل صفحة فعلية كُتبت فوقها.
- **لا اختبار ضغط تزامن.** يُختبر مفتاح الخطة الفريد ومفتاح عدم التكرار، لكن
  مجموعة الاختبارات لا تشغّل سباقًا مستمرًا بين منفّذين كثيرين.
- **لا رسم ارتباطات اعتباطي.** سير العمل الوحيد المنفَّذ هو `User has_many :notes`
  المُفصح عنه.
- **لا محوّل ActiveStorage ولا واجهة برمجية خارجية ولا مهمة خلفية.**
- **لا سطح ويب.** لا يوجد مسار للمحو أو قراءة الإيصالات أو حذفها، فلا توجد نقطة
  نهاية مُصادَق عليها للاختبار.
- **لا تدوير مفاتيح.** الإيصالات الموقّعة بمفتاح سابق تفشل في التحقق ما لم يكن
  ذلك المفتاح متاحًا بعد.
- **لا قياس أداء ولا قياس تحجيم.** تستخدم المجموعة بيانات اختبار صغيرة.

</div>

