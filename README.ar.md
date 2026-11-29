<div dir="rtl" align="right">

<p align="center"><img src="assets/negative-mark.svg" alt="Negative" width="72" height="72"></p>

# Railtracks

**تخطيط سياسات الاحتفاظ في Rails وأدلة محو قابلة للتحقق — ضابط تقني، وليس مشورة قانونية.**

[English](README.md) | **العربية**

[![Ruby](https://img.shields.io/badge/RUBY-4.0-cc342d?style=for-the-badge&logo=ruby&logoColor=white&labelColor=1b1f27)](https://www.ruby-lang.org/)
[![Rails](https://img.shields.io/badge/RAILS-8.1-cc0000?style=for-the-badge&logo=rubyonrails&logoColor=white&labelColor=1b1f27)](https://rubyonrails.org/)
[![PostgreSQL](https://img.shields.io/badge/POSTGRESQL-18-4169e1?style=for-the-badge&logo=postgresql&logoColor=white&labelColor=1b1f27)](https://www.postgresql.org/)
[![CI](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml/badge.svg)](https://github.com/Sifr-Dev/Railtracks/actions/workflows/ci.yml)

## نظرة عامة

Railtracks تطبيق Rails يسمح بالإفصاح عمّا هي حقول النماذج التي تحوي بيانات
شخصية، وما الذي يجب أن يحدث لها، ولماذا يُحتفظ بأي شيء منها. يحوّل التطبيق
إفصاحًا مُتحقَّقًا منه إلى خطة محو غير قابلة للتغيير مرتبطة برمز ذاتي مستعار
(pseudonymous subject token)، وينفّذ إجراءات الحذف وإخفاء الهوية والاحتفاظ
داخل معاملة واحدة، ثم يخزّن إيصالات (receipts) ملحقة فقط (append-only)
موقّعة بـ HMAC ومُتحقَّق منها. الإفصاحات غير المعروفة أو المشوّهة تفشل مغلقة
(fail closed).

لا تُخزَّن في الإيصال إلا حصيلة الإجراءات والرمز المستعار واسم النموذج وبصمة
المخطط ووقت الإكمال وبصمتان؛ ولا يُخزَّن مرجع الشخص الأصلي إطلاقًا.

## الإمكانات الحالية

- **خطط محو مُتحقَّقة وغير قابلة للتغيير.** الحذف وإخفاء الهوية والاحتفاظ
  إجراءات صريحة، والاحتفاظ ببيانات يتطلب تبريرًا.
  الإثبات: `app/models/railtracks/registry.rb`،
  `test/models/railtracks/registry_test.rb` (`builds an immutable action plan for a
  subject`، `requires an explicit justification for retained data`).
- **تدقيق تغطية المخطط** يقارن الحقول المُفصح عنها بأعمدة النموذج الفعلية،
  ويبلّغ عن الإفصاحات غير المعروفة والأعمدة غير المُفصح عنها.
  الإثبات: `app/models/railtracks/schema_audit.rb`،
  `test/models/railtracks/schema_audit_test.rb`.
- **تنفيذ محو داخل معاملة** يتطلب تغطية كاملة للنموذج المستهدف، ويطبّق
  الإجراءات في معاملة PostgreSQL واحدة، ويعيد إيصالًا يحوي رمزًا مستعارًا
  بـ HMAC ونتائج الإجراءات وطابعًا زمنيًا بتوقيت UTC وبصمة مخطط.
  الإثبات: `app/models/railtracks/erasure_execution.rb`،
  `test/models/railtracks/erasure_execution_test.rb` (بما في ذلك التراجع
  rollback عند فشل كتابة لاحقة).
- **محو ارتباطات محدود النطاق** لعلاقة `User has_many :notes` المُفصح عنها
  صراحةً، مع اشتراط المخططين قبل أي كتابة.
  الإثبات: `app/models/railtracks/association_erasure_execution.rb`،
  `test/models/railtracks/association_erasure_execution_test.rb`.
- **تخزين إيصالات ملحق فقط بفرض عدم قابلية التغيير من قاعدة البيانات.**
  المشغّلات (triggers) ترفض التحديث والحذف والتفريغ، ومفاتيح الـ idempotency
  الفريدة تجمع الطلبات المكرّرة على أول صف دليل.
  الإثبات: `app/models/railtracks/receipt_store.rb`،
  `test/models/railtracks/erasure_receipt_integrity_test.rb`،
  `test/models/railtracks/receipt_store_test.rb`.
- **تواريخ استحقاق الاحتفاظ من أطول مدة مُفصح عنها**، مع سلوك دقيق عند
  الحدود وحدّ استعلام محدود.
  الإثبات: `app/models/railtracks/retention_period.rb`،
  `app/models/railtracks/due_for_erasure.rb`،
  `test/models/railtracks/due_for_erasure_test.rb`.
- **تقارير استحقاق تفشل مغلقة** بثلاث سلال صريحة: مدخلات مستحقة، وإيصالات
  بلا تاريخ لأن نموذجها لم يعد مُفصحًا عنه، وإيصالات غير قابلة للتحقق تفشل في
  فحص HMAC/البصمة الخاص بها. تعيد `Report#complete?` القيمة `false` كلما جرى
  تخطّي دليل أو اقتطاعه.
  الإثبات: `app/models/railtracks/due_for_erasure.rb`،
  `test/models/railtracks/due_for_erasure_test.rb`.
- **لا يوجد مسار (route) يمحو الإيصالات أو يقرأها أو يحذفها.** سير العمل واجهة
  برمجية على مستوى الخدمة الموثوقة. الإثبات:
  `test/models/railtracks/erasure_receipt_integrity_test.rb`
  (`there is no route that erases, reads, or deletes receipts`)،
  `config/routes.rb`.

## التثبيت والإعداد

المتطلبات: Ruby 4.0.10 وPostgreSQL 18، وكلاهما مثبّت هنا عبر `mise` وBundler.
التطوير والاختبار يستخدمان عنقودًا محليًا داخل المشروع على المنفذ `55432`،
وليس خدمة النظام.

```sh
git clone https://github.com/Sifr-Dev/Railtracks.git
cd Railtracks
mise install --locked
mise exec -- bundle install

mkdir -p .local
initdb -D "$PWD/.local/pgdata" --encoding=UTF8 --locale=C.UTF-8 --auth=trust
pg_ctl -D "$PWD/.local/pgdata" -o "-p 55432 -k $PWD/.local" -l "$PWD/.local/pg.log" start
createdb -h "$PWD/.local" -p 55432 railtracks_development
createdb -h "$PWD/.local" -p 55432 railtracks_test
createdb -h "$PWD/.local" -p 55432 railtracks_queue
mise exec -- bin/rails db:prepare
```

أوقف الخادم المحلي عند الانتهاء:

```sh
pg_ctl -D "$PWD/.local/pgdata" stop
```

ملفّا `config/master.key` والمجلد `.local/` غير مُضمَّنين في المستودع. العنقود
المحلي يستخدم مصادقة الثقة (trust) على مقبس Unix خاص فقط.

### الترقية من هوية سابقة

أُعيدت تسمية هذا المشروع إلى Railtracks دون أي أسماء توافق. تغيّرت مساحة
الأسماء في Ruby ونطاق الإيصالات وبادئة الرمز الذاتي وأسماء دوال الحماية في
PostgreSQL وأسماء قواعد البيانات جميعًا، لذا لا يمكن إعادة استخدام قاعدة
بيانات قائمة كما هي. أعد إنشاء قواعد البيانات بالأسماء الجديدة
(`railtracks_development`، `railtracks_test`، `railtracks_queue`) ثم شغّل
`bin/rails db:prepare` مرة أخرى.

تُرفض الإيصالات المكتوبة بالبادئة القديمة للرمز الذاتي من قِبل فحص الصيغة
الجديد. صدّر أي صفوف يجب الاحتفاظ بها قبل إعادة إنشاء قاعدة البيانات؛ فترحيل
إعادة التسمية في المكان غير متوفر عمدًا لأن البادئة جزء من الدليل الموقّع ولا
يمكن إعادة كتابتها دون إعادة توقيعه.

## البدء السريع

بعد إتمام خطوات التثبيت أعلاه، ولنفترض أن لديك إفصاحًا في
`config/erasure.example.yml` ونموذج `User` محمّلًا:

```sh
mise exec -- bin/rails runner 'puts Railtracks::SchemaAudit.new(
  Railtracks::Registry.from_yaml("config/erasure.example.yml"), [User]
).findings.map(&:message)'
```

هذا يطبع فروقات التغطية بين الإفصاح والمخطط الفعلي. عندما تكون القائمة فارغة
تكون التغطية مكتملة بالنسبة للنموذج المدقَّق.

## الاستخدام

كل الواجهة البرمجية على مستوى الخدمة؛ لا توجد نقطة نهاية HTTP للمحو أو
للإيصالات، وهذا مقصود.

### 1. تعريف الإفصاح وبناء الخطة

```ruby
registry = Railtracks::Registry.from_yaml(Rails.root.join("config/erasure.example.yml"))

plan = registry.plan(subject: "subject-1", as_of: Time.now.utc)
plan.each { |entry| puts "#{entry[:model]}.#{entry[:column]} => #{entry[:action]} due #{entry[:due_at]}" }
```

`plan` مصفوفة مجمّدة (frozen) من الهاشات المجمّدة؛ لا يمكن تعديل خطة بعد
بنائها.

### 2. التنفيذ وتسجيل الإيصال في نداء واحد

```ruby
secret = Rails.application.credentials.railtracks_secret
execution = Railtracks::ErasureExecution.new(
  registry: registry,
  model_classes: [User, Note],
  secret: secret
)
recorded = Railtracks::RecordedErasureExecution.new(
  execution: execution,
  store: Railtracks::ReceiptStore.new(secret: secret)
).call("subject-1", idempotency_key: "request-key-0001")

recorded.verified?(secret)   # => true
```

المفتاح السري يمرّره المستدعي؛ لا يقرأ Railtracks متغيّر بيئة بعينه. استخدم
`Rails.application.credentials` أو أي مدير أسرار، ولا تُضمّن المفتاح في
المستودع.

### 3. استعلام المستحق للمحو

```ruby
report = Railtracks::DueForErasure.new(registry: registry, secret: secret).call(limit: 100)

report.due_count
report.complete?
report.entries
report.undatable
report.unverifiable
```

```text
report.due_count     عدد الإيصالات التي انقضت أطول مدة احتفاظ مُفصح عنها
report.complete?     false إذا جرى تخطّي أو اقتطاع أي دليل
report.entries       Data objects تحوي subject_token وmodel وdue_at وretention
report.undatable     إيصالات سليمة بلا إفصاح حالي
report.unverifiable  إيصالات فشلت في HMAC أو البصمة
```

هذا استعلام إداري محدود، وليس سير عمل حذف. لا يعيد أبدًا إخفاء دليل لا يستطيع
تفسيره؛ بل يضع كل إيصال في سلة واحدة صريحة.

## مرجع الإعدادات وواجهة API

### صيغة الإفصاح (`config/erasure.example.yml`)

```yaml
declarations:
  - model: User
    column: email
    category: contact
    action: pseudonymize
    retention: 30 days
    justification:
  - model: Invoice
    column: tax_id
    category: identifier
    action: retain
    retention: 7 years
    justification: Statutory accounting record
```

| الحقل | النوع | القواعد |
| --- | --- | --- |
| `model` | String | اسم ثابت بصيغة `User` أو `Admin::User`، ويطابق `\A[A-Z][A-Za-z0-9_:]*\z` |
| `column` | String | اسم عمود بصيغة snake_case، ويطابق `\A[a-z_][a-z0-9_]*\z` |
| `category` | Symbol/String | تصنيف صغير بصيغة snake_case مثل `contact` أو `identifier` |
| `action` | Symbol/String | واحد من `delete` أو `pseudonymize` أو `retain` |
| `retention` | String | إلزامي؛ الصيغة `N` ثم `day(s)` أو `week(s)` أو `month(s)` أو `year(s)` |
| `justification` | String | إلزامي وغير فارغ عندما يكون `action: retain` |

دلالات المدد: الشهر = 30 يومًا (2,592,000 ثانية)، والسنة = 365 يومًا
(31,536,000 ثانية)، والحد الأقصى 100 سنة. أي مدة أخرى أو صفرية أو أكبر من
الحد ترفع `Railtracks::Registry::InvalidDeclaration`.

### واجهات Ruby الأساسية

| الواجهة | الغرض |
| --- | --- |
| `Railtracks::Registry.from_yaml(path)` | تحميل الإفصاح والتحقق منه |
| `Registry#plan(subject:, as_of:)` | خطة مجمّدة مع تواريخ استحقاق اختيارية |
| `Railtracks::SchemaAudit.new(registry, models).findings` | فروقات التغطية |
| `Railtracks::ErasureExecution#call(subject_ref, model:, audit_models:)` | تنفيذ معاملة واحدة وإرجاع إيصال |
| `Railtracks::AssociationErasureExecution` | سير عمل `User -> notes` المحدود |
| `Railtracks::ReceiptStore#record(...)` / `#find_by_idempotency_key` | تخزين الإيصالات والاستعلام عنها |
| `Railtracks::RecordedErasureExecution#call` | تنفيذ + تخزين في نداء واحد |
| `Railtracks::DueForErasure#call(limit:, subject_token:)` | تقرير الاستحقاق المغلق |

### متغيّرات البيئة

| المتغيّر | الافتراضي | الغرض |
| --- | --- | --- |
| `RAILTRACKS_DB_HOST` | `.local/` داخل المشروع | مضيف PostgreSQL |
| `RAILTRACKS_DB_PORT` | `55432` | منفذ PostgreSQL |
| `RAILTRACKS_DB_USER` | فارغ | مستخدم قاعدة البيانات |
| `RAILTRACKS_DB_PASSWORD` | فارغ | كلمة مرور قاعدة البيانات |
| `RAILS_MAX_THREADS` | `5` | حجم تجمّع الاتصالات |
| `RAILTRACKS_DATABASE_PASSWORD` | — | كلمة مرور الإنتاج فقط |

## البنية والتنفيذ

```text
app/models/railtracks
  registry.rb                     declaration validation and plan construction
  retention_period.rb             bounded duration parsing and due dates
  schema_audit.rb                 declared-vs-actual column coverage
  schema_fingerprint.rb           stable plan/schema digest
  subject_token.rb                HMAC pseudonymous subject identifiers
  erasure_execution.rb            transactional delete/pseudonymize/retain
  association_erasure_execution.rb  bounded User -> notes workflow
  erasure_receipt.rb              append-only evidence record
  receipt_store.rb                idempotent receipt persistence
  recorded_erasure_execution.rb   execution + receipt in one call
  due_for_erasure.rb              fail-closed retention report
config/erasure.example.yml        declaration format example
test/models/railtracks            model and database-integrity suites
```

مسار التنفيذ: يُتحقَّق من الإفصاح عند البناء، ثم تُدقَّق التغطية قبل أي كتابة،
ثم تُطبَّق الإجراءات داخل معاملة PostgreSQL واحدة. الإيصال يُبنى من حصيلة
الإجراءات المرتّبة ويُوقّع بـ HMAC؛ ويمنع نموذج `ErasureReceipt` أي تعديل بعد
الحفظ، وتفرض مشغّلات قاعدة البيانات رفض `UPDATE` و`DELETE` و`TRUNCATE`.

## التحقق

نُفِّذت الأوامر التالية في 2026-11-29 على Linux x86-64 مع Ruby 4.0.10 وRails
8.1.4.1 وPostgreSQL 18.7:

```sh
mise exec -- bin/rails test
mise exec -- bin/rubocop
bundle exec brakeman --quiet --no-pager --exit-on-warn --exit-on-error
```

النتيجة المرصودة:

- `bin/rails test`: **53 تشغيلًا، 201 تأكيدًا، 0 فشل، 0 خطأ، 0 تخطٍّ**.
  اختبار قائم واحد يُعلَّم من Minitest بأنه بلا تأكيدات؛ وهو يستدعي مشغّل
  قاعدة بيانات ويتحقق عبر فشل SQL بدل تأكيدات Minitest.
- `bin/rubocop`: 53 ملفًا مفحوصًا، 0 مخالفة.
- Brakeman: 0 تحذيرات أمنية، 0 أخطاء.
- الأمر `bin/brakeman` نفسه يضيف `--ensure-latest`، وفحص التحديث لا يصل إلى
  الشبكة على هذا المضيف؛ لذا نُفِّذ الفحص عبر `bundle exec brakeman`
  لتجاوز فحص الإصدار فقط. يستخدم CI الغلاف الأصلي.

## استكشاف الأخطاء وإصلاحها

- **`PG::ConnectionBad` أو `could not connect to server`**: العنقود المحلي غير
  مشغّل. تحقّق بـ `pg_isready -h "$PWD/.local" -p 55432` ثم شغّله بـ `pg_ctl`
  كما في خطوات التثبيت. تذكّر أن الخادم النظامي على `5432` غير مستخدم هنا.
- **`database "railtracks_test" does not exist`**: أنشئ قواعد البيانات الثلاث
  ثم أعد `bin/rails db:prepare`.
- **`Unsupported retention period`**: الصيغة المقبولة `30 days` أو `7 years`
  فقط، ولا تُقبل الأرقام المجرّدة أو الوحدات الأخرى.
- **`Retention of ... requires a justification`**: أضف `justification` غير
  فارغ لكل إفصاح إجراءه `retain`.
- **`SchemaMismatch` عند التنفيذ**: التدقيق وجد عمودًا مُفصحًا غير موجود أو
  عمودًا فعليًا بلا إفصاح. شغّل `SchemaAudit` وطابق النتائج مع المخطط.
- **إيصالات لا تتحقق بعد تغيير المفتاح السري**: تدوير المفتاح يُبطل التحقق من
  الإيصالات القديمة ما لم يُحتفظ بالمفتاح القديم. هذا سلوك متوقّع، ويُذكر في
  القيود.
- **اختبارات تفشل بعد إعادة التسمية القديمة**: أي قاعدة بيانات تحمل البادئة
  القديمة للرمز الذاتي سترفضها فحوص الصيغة. أعد إنشاء القواعد كما في قسم
  الترقية.

## القياسات

لا توجد قياسات أداء منشورة. سير العمل موجّه نحو الصحة والأدلة، ولم تُقس أو
يُدَّع أي إنتاجية (throughput).

## القيود

- يتحقق السجل من الإفصاحات لكنه لا يثبت تغطية المخطط بالكامل وحده؛ يبلّغ
  `SchemaAudit` عن الفجوات، ويرفض التنفيذ التغطية الجزئية للنموذج المستهدف.
- محو الارتباطات محدود عمدًا بسير عمل واحد مُفصح عنه هو
  `User has_many :notes`. اكتشاف الارتباطات الاعتباطي غير منفّذ.
- محو مرفقات ActiveStorage ومعالجة المهام الخلفية غير منفّذين.
- لا توجد شهادة امتثال ولا مشورة قانونية؛ المخرجات دليل تقني.
- لا توجد نقطة نهاية ويب موثّقة للمحو، وهذا بالتصميم.
- الإيصال يثبت ما نفّذه هذا النظام وسجّله؛ ولا يثبت أن نسخة احتياطية أو نسخة
  متماثلة أو نظامًا خارجيًا محا نسخته.
- تُشتق مدد الاحتفاظ من الإفصاحات؛ النموذج المفقود أو غير القابل للتأريخ يجعل
  التقرير غير مكتمل بدل أن يظهر مستحقًا بصمت.
- تدوير المفتاح السري يُبطل التحقق من الإيصالات المنشأة بالمفتاح القديم ما لم
  يُحتفظ بالمفتاح القديم.

## خارطة الطريق (غير منفّذة)

- رسوم ارتباطات مُفصح عنها تتجاوز سير العمل المحدود الواحد.
- محو مرفقات ActiveStorage ومحو الأنظمة الخارجية.
- تنفيذ خلفي بنفس ضمانات الإيصالات.
- حزمة أدلة موقّعة قابلة للتصدير للمدققين.
- دعم تدوير المفاتيح مع إبقاء الإيصالات التاريخية قابلة للتحقق.
- تخويل متعدد المستأجرين وسطح مشغّل موثّق.

## الترخيص

**لا يُمنح أي ترخيص.** لا يحتوي هذا المستودع على ملف `LICENSE` ولا على أي بيان
آخر — بيانات وصفية أو شارة أو ملاحظة إصدار أو بيان حزمة — يمنح حقوق إعادة
الاستخدام. جميع الحقوق محفوظة لصاحب حقوق النشر: النسخ أو التعديل أو إعادة
التوزيع أو الترخيص من الباطن لهذا الكود يتطلب إذنًا كتابيًا. على وجه الخصوص،
هذا المشروع ليس مرخّصًا بـ MIT حتى لو أظهرته قائمة مجلدات أو ماسح أو مُجمّع
على هذا النحو.

---

[English README](README.md) · [Negative](https://github.com/Sifr-Dev)

</div>
