<p align="center"><img src="assets/brand/product.svg" alt="Railtracks" width="64" height="64"></p>

<div dir="rtl" align="right">

# Railtracks

[English](README.md) | **العربية**

[![Ruby](https://img.shields.io/badge/RUBY-4.0-cc342d?style=for-the-badge&logo=ruby&logoColor=white&labelColor=1b1f27)](https://www.ruby-lang.org/)
[![Rails](https://img.shields.io/badge/RAILS-8.1-cc0000?style=for-the-badge&logo=rubyonrails&logoColor=white&labelColor=1b1f27)](https://rubyonrails.org/)
[![SQLite](https://img.shields.io/badge/SQLITE-3.54-003b57?style=for-the-badge&logo=sqlite&logoColor=white&labelColor=1b1f27)](https://www.sqlite.org/)
[![PostgreSQL](https://img.shields.io/badge/POSTGRESQL-18-4169e1?style=for-the-badge&logo=postgresql&logoColor=white&labelColor=1b1f27)](https://www.postgresql.org/)
[![CI](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml/badge.svg)](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml)

تخطيط للاحتفاظ بالبيانات وأدلة محو قابلة للتحقق لـ Rails. هذه أداة تقنية
وليست استشارة قانونية.

تُعلن أي أعمدة النماذج تحوي بيانات شخصية، وما يجب أن يحدث لكل عمود، ولماذا
يُحتفَظ بأي شيء. يتحقق Railtracks من هذا الإفصاح مقابل أعمدة النماذج الفعلية،
ويبني خطة محو ثابتة لشخص واحد، وينفّذها في معاملة واحدة بقاعدة البيانات، ثم
يخزّن إيصالًا يكشف العبث. الإيصال موقّع بـ HMAC وللإلحاق فقط: ترفض مشغّلات
قاعدة البيانات التحديث والحذف، وترفض كذلك التفريغ (TRUNCATE) على PostgreSQL
طالما يحوي الجدول دليلًا. الإفصاحات المجهولة أو الناقصة أو المشوهة تفشل مغلقة
قبل أي كتابة.

## ما الذي يفعله

- **يُفصح عن البيانات الشخصية صراحةً.** يجب أن يكون لكل عمود في نموذج مُدار
  إجراء واضح: `delete` أو `pseudonymize` أو `retain`. والاحتفاظ يتطلب تبريرًا
  مكتوبًا.
- **يدقّق تغطية المخطط.** يقارن `SchemaAudit` الإفصاحات بأعمدة النماذج
  المحمّلة، ويبلّغ عن النماذج المجهولة والأعمدة المجهولة والأعمدة غير
  المُفصح عنها.
- **يبني خطة ثابتة.** تسجّل الخطة الإجراء والتصنيف ومدة الاحتفاظ وتاريخ
  الاستحقاق لكل عمود. ويحوّل `SchemaFingerprint` أعمدة النموذج والإفصاحات إلى
  بصمة SHA-256 ثابتة.
- **ينفّذ داخل معاملة.** يجد المنفّذ الشخص بمرجعه، ويغيّر الأعمدة المُفصح عنها
  فقط، ويُرجع الخطة كاملة إذا فشل أي إجراء. الأعمدة المُحتفَظ بها لا تُلمس.
- **يسجّل الدليل.** يحوي الإيصال رمز الشخص المستعار، واسم النموذج، وبصمة
  المخطط، ونتائج الإجراءات، ووقت الإكمال بتوقيت UTC، وبصمة SHA-256، وتوقيع
  HMAC-SHA256. ولا يخزّن مرجع الشخص الأصلي ولا أي قيمة حقل.
- **يفرض التخزين للإلحاق فقط.** مفاتيح الخطة وعدم التكرار الفريدة تمنع تكرار
  الدليل، ويرفض Active Record تحديث إيصال مخزّن، وترفض مشغّلات قاعدة البيانات
  `UPDATE` و`DELETE` على الصفوف، إضافة إلى `TRUNCATE` عندما يحوي جدول
  PostgreSQL دليلًا.
- **يبلّغ عن المستحق دون إخفاء الفجوات.** يفصل `DueForErasure` الإيصالات
  المستحقة عن غير القابلة للتأريخ وغير القابلة للتحقق، وتكون
  `Report#complete?` مساوية لـ `false` كلما جرى تخطّي دليل أو اقتطاعه.
- **لا يملك مسار ويب للمحو.** سير العمل واجهة برمجية داخلية لكود التطبيق
  الموثوق.

## المتطلبات

- Ruby 4.0.10 وRails 8.1، مثبّتان عبر `mise` وBundler.
- SQLite للتطوير المحلي والعرض التجريبي ومجموعة الاختبارات.
- PostgreSQL 18 لمخزن الأدلة في بيئة منشورة. تشغّل CI مصفوفة الاختبارات على
  المحوّلين.

## التثبيت

```sh
git clone https://github.com/Sifr-Dev/Railtracks.git
cd Railtracks
mise install --locked
mise exec -- bundle install
```

## البدء السريع

المحوّل الافتراضي هو SQLite. ينشئ الأمر التالي
`storage/development.sqlite3` وينفّذ الحلقة كاملة: التحقق من إفصاح العرض
التجريبي، وبناء الخطة، ومحو شخص واحد، وكتابة الإيصال، والتحقق من النتيجة.

```sh
mise exec -- bin/rails db:prepare
mise exec -- bin/rails runner script/core_loop.rb
```

هذا هو الناتج الفعلي لتشغيله في 2025-02-18 (النص الكامل في
[`docs/verification.md`](docs/verification.md)):

```text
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
    { "column": "created_at", "action": "retained" },
    { "column": "email", "action": "pseudonymized" },
    { "column": "id", "action": "retained" },
    { "column": "name", "action": "deleted" },
    { "column": "subject_ref", "action": "pseudonymized" },
    { "column": "updated_at", "action": "retained" }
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

القيم الأصلية لم تعد موجودة في الصف ولا في الجدول؛ والصف باقٍ بمفتاحه
الأساسي وطوابع الوقت المُحتفَظ بها؛ والإيصال المخزّن يتحقق بالمفتاح السري
الذي وقّعه. لا يحوي الإيصال البريد الأصلي ولا الاسم ولا مرجع الشخص الأصلي.

لاستخدام ملف SQLite آخر أو قاعدة PostgreSQL:

```sh
RAILTRACKS_SQLITE_DATABASE=/path/to/railtracks.sqlite3 mise exec -- bin/rails db:prepare

RAILTRACKS_DB_ADAPTER=postgresql mise exec -- bin/rails db:prepare
```

تُضبط اتصالات PostgreSQL عبر `RAILTRACKS_DB_HOST` و`RAILTRACKS_DB_PORT`
و`RAILTRACKS_DB_USER` و`RAILTRACKS_DB_PASSWORD`. يدعم المشروع عنقودًا محليًا
على المنفذ 55432، وتتوقع بيئة الإنتاج قاعدة بياناتها الخاصة.

## صيغة الإفصاح

الإفصاح ملف YAML فيه قائمة `declarations` عليا. يجب أن يظهر كل عمود في نموذج
مُدار.

```yaml
declarations:
  - model: User
    column: email
    category: contact
    action: pseudonymize
    retention: 30 days

  - model: User
    column: name
    category: contact
    action: delete
    retention: 30 days

  - model: User
    column: id
    category: identifier
    action: retain
    retention: 7 years
    justification: Primary key required to keep the audit row linkable

  - model: User
    column: created_at
    category: metadata
    action: retain
    retention: 7 years
    justification: Audit timestamp

  - model: User
    column: updated_at
    category: metadata
    action: retain
    retention: 7 years
    justification: Audit timestamp
```

| المفتاح | القيم المقبولة |
| --- | --- |
| `model` | اسم صنف Ruby محمّل مثل `User` |
| `column` | عمود حقيقي في قاعدة البيانات على ذلك النموذج |
| `category` | تصنيف بأحرف صغيرة مثل `contact` أو `identifier` |
| `action` | `delete` أو `pseudonymize` أو `retain` |
| `retention` | عدد موجب متبوع بـ `day(s)` أو `week(s)` أو `month(s)` أو `year(s)`، بحد أقصى 100 سنة |
| `justification` | مطلوب وغير فارغ عندما يكون الإجراء `retain` |

المثال الكامل في [`config/erasure.example.yml`](config/erasure.example.yml)،
وإفصاح العرض التجريبي المستخدم في البدء السريع هو
[`config/erasure.demo.yml`](config/erasure.demo.yml).

يجري التحقق عند إنشاء `Railtracks::Registry`. أسماء النماذج غير الصالحة
والإجراءات المجهولة والمدد غير القابلة للتحليل والاحتفاظ بلا تبرير ترفع
`Railtracks::Registry::InvalidDeclaration` أو
`RetentionJustificationRequired`. وتُفحص التغطية بشكل منفصل عبر
`SchemaAudit`؛ ويرفض التنفيذ نموذجًا مستهدفًا فيه عمود مجهول أو غير مُفصح عنه.

## استخدام الواجهة

```ruby
registry = Railtracks::Registry.from_yaml(Rails.root.join("config/erasure.yml"))
secret = ENV.fetch("RAILTRACKS_SECRET")

execution = Railtracks::ErasureExecution.new(
  registry: registry,
  model_classes: [ User, Note ],
  secret: secret
)
store = Railtracks::ReceiptStore.new(secret: secret)

receipt = Railtracks::RecordedErasureExecution.new(execution: execution, store: store).call(
  "subject-123",
  idempotency_key: "request-2025-02-18-0001"
)

receipt.verified?(secret)  # => true
receipt.actions            # => [{"column" => "email", "action" => "pseudonymized"}, ...]
```

ينفّذ `RecordedErasureExecution` الخطة ويكتب الإيصال في معاملة واحدة. وإذا
تعذّرت كتابة الإيصال، يُرجع المحو كاملًا. والنداء المتكرر بالشخص والنموذج
وبصمة المخطط نفسها يعيد الإيصال الموجود بدل أن يمحو مرة أخرى.

التخطيط والتدقيق لا يكتبان شيئًا:

```ruby
registry.plan(subject: "subject-123", as_of: Time.now.utc).each do |entry|
  puts "#{entry[:model]}.#{entry[:column]} => #{entry[:action]} (due #{entry[:due_at]})"
end

findings = Railtracks::SchemaAudit.new(registry, [ User, Note ]).findings
findings.each { |finding| puts "#{finding.kind}: #{finding.message}" }
```

ويُبلّغ عن العمل المستحق من الإيصالات المخزّنة، لا من الصفوف الحية:

```ruby
report = Railtracks::DueForErasure.new(registry: registry, secret: secret).call(limit: 100)
abort "incomplete evidence" unless report.complete?
report.entries.each { |entry| puts "#{entry.subject_token} due #{entry.due_at}" }
```

## سجل الدليل

يخزّن جدول `railtracks_erasure_receipts` الحقول `subject_token` و`model`
و`schema_fingerprint` و`idempotency_key` و`actions` و`completed_at`
و`fingerprint` و`signature`. الحمولة القانونية هي:

```json
{
  "domain": "railtracks.erasure-receipt.v1",
  "subject_token": "railtracks:<64 hex>",
  "model": "User",
  "schema_fingerprint": "<64 hex>",
  "actions": [{ "column": "email", "action": "pseudonymized" }],
  "completed_at": "2025-02-18T17:42:51.553401Z"
}
```

`fingerprint` هو SHA-256 لتلك الحمولة، و`signature` هو HMAC-SHA256 لنفس
الحمولة. يعيد التحقق حساب الاثنين من الصف المخزّن ويقارنهما بزمن ثابت. حدّ
الإلحاق فقط مفروض من قاعدة البيانات، لا من Ruby وحدها. التفاصيل الكاملة في
[`docs/architecture.md`](docs/architecture.md).

## التحقق

```sh
mise exec -- bin/rails test
mise exec -- bin/rubocop
```

النتائج في 2025-02-18 مع Ruby 4.0.10 وRails 8.1.4.1:

- SQLite: **54 تشغيلًا، 203 تأكيدات، 0 فشل، 0 أخطاء، 0 تخطٍّ**.
- PostgreSQL: **54 تشغيلًا، 203 تأكيدات، 0 فشل، 0 أخطاء، 0 تخطٍّ**.
- RuboCop: **فُحص 54 ملفًا، بلا مخالفات**.
- Brakeman 8.1.1: **0 تحذيرات أمنية، 0 أخطاء**.
- قاعدة SQLite جديدة نفّذت الترحيلات الأربعة، بما فيها مشغّلا الإلحاق فقط.
  وقاعدة PostgreSQL جديدة نفّذت الشيء نفسه.
- يطبع Minitest ملاحظة واحدة «Test is missing assertions» لاختبار يفحص فهرسًا
  فريدًا عبر SQL خام ويعتمد على رفع `RecordNotUnique`؛ وهو ليس اختبارًا
  متخطّى ولا ناجحًا بصمت.

النص الكامل ومخرجات الترحيل والفجوات في
[`docs/verification.md`](docs/verification.md).

## ما لا يفعله

- لا يمحو النسخ الاحتياطية ولا النسخ المتماثلة ولا اللقطات ولا ملفات سجل الكتابة
  المسبقة ولا الصفحات الحرة ولا الأنظمة الخارجية.
- لا يكتب فوق الوسائط الفعلية ولا يوفّر تعقيمًا للوسائط.
- لا يكتشف الارتباطات الاعتباطية ولا العلاقات متعددة الأشكال ولا جداول الوصل
  ولا النسخ غير المُطبّعة.
- لا يمحو مرفقات ActiveStorage ولا فهارس البحث ولا الذاكرات المؤقتة ولا حمولات
  قوائم الانتظار.
- لا ينفّذ المحو في مهمة خلفية بنفس ضمانات الإيصال.
- لا يصدّر حزمة أدلة موقّعة للمدققين.
- لا يدوّر المفاتيح مع إبقاء الإيصالات التاريخية قابلة للتحقق.
- لا يوفّر سطح مشغّل مُصادَقًا عليه ولا تخويلًا متعدد المستأجرين.
- لا يقرر ما إذا كان الإفصاح أو مدة الاحتفاظ قانونيين. هذه أداة تقنية وليست
  استشارة قانونية.

## القيود

الخلاصة: الإيصال يثبت ما نفّذه هذا التطبيق وسجّله، ولا يثبت أن كل نسخة اختفت.
التغطية محدودة بأصناف النماذج والارتباطات التي تمررها؛ والإفصاح قد يكون كاملًا
ومع ذلك خاطئًا؛ و`delete` يضع `NULL` في العمود بدل حذف الصف؛ ويعتمد HMAC على
مفتاح سري وعلى مشغّل قاعدة بيانات موثوق؛ والاحتفاظ حساب مدة ثابتة لا تقويم
قانوني.

اقرأ [`docs/limits.md`](docs/limits.md) قبل الاعتماد على الناتج.

## الوثائق

- [`docs/architecture.md`](docs/architecture.md): الإفصاحات والمخطِّط والمنفّذ
  وصيغة الدليل وحدّ الثقة.
- [`docs/verification.md`](docs/verification.md): الأوامر والناتج الحقيقي وما
  لا يغطيه الاختبار.
- [`docs/limits.md`](docs/limits.md): حدود النطاق والتخزين والسلامة.
- [`docs/ar/`](docs/ar/): الوثائق العميقة نفسها بالعربية.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://sifr.is-a.dev/p/railtracks/">Railtracks</a> · part of <a href="https://sifr.is-a.dev">Sifr</a> · <a href="assets/brand/README.md">Brand assets</a></sub></p>

## الترخيص

MIT. راجع [`LICENSE`](LICENSE).

حقوق النشر (c) 2026 Mohamed Salahy

---

[English README](README.md)

</div>
