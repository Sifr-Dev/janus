<div dir="rtl" align="right">

# Janus

<p align="center"><img src="assets/brand/product.svg" alt="Janus" width="64" height="64"></p>

[English](README.md) | **العربية**

Janus طرفية مرسومة على GPU لـ Linux. لوحاتها عمليات ابن حقيقية على PTY، ويعيش محلّل VT وشبكة الخلايا لكل لوحة داخل عملية التطبيق. لا توجد خدمة طرفية خلفية ولا محرّك مُضاعِف.

<p>
  <a href="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Zig 0.17.1" src="https://img.shields.io/badge/ZIG-0.17.1-ffb86b?logo=zig&logoColor=white">
  <img alt="اختبارات: 19 ناجحًا" src="https://img.shields.io/badge/TESTS-19_PASSING-39c5cf">
  <img alt="الترخيص: MIT" src="https://img.shields.io/badge/LICENSE-MIT-2ea043">
</p>

## ما هو Janus

يعمل Janus كعملية واحدة داخل جلسة Wayland. تأتي النافذة وجهاز GPU وأطلس النصوص وحلقة الأحداث من Phantom، الإطار الذي بُني عليه. كل لوحة عملية ابن مرتبطة بطرفية زائفة (PTY)، وتُحفظ حالة الطرفية لتلك اللوحة داخل Janus: المحلّل وشبكة الخلايا وسجل التمرير والتحديد.

يسمّيها الكود لوحات، ويعاملها شريط التبويبات كتبويبات. تُعرض شبكة واحدة في كل مرة، ولا يقسّم Janus النافذة إلى بلاطات.

Janus موجّه لمستخدمي Linux وWayland الذين يريدون طرفية صغيرة يقتصر أثرها وقت التشغيل على الملف التنفيذي وlibc ومدير التركيبات وبرنامج تشغيل Vulkan اختياري. وهو أيضًا تطبيق مرجعي مقروء لإطار Phantom، ويناسب من يحتاج إلى أن تتلقى Vim وless وreadline البايتات نفسها التي تتوقعها من لوحة المفاتيح.

لا يصلح Janus لحفظ الجلسات، أو فصل الجلسة عن الطرفية، أو تقسيم النافذة، أو الصور داخل الطرفية، أو البرامج التي تتعامل مع الفأرة، ولا لـ X11 أو macOS أو Windows. يوضّح [docs/limits.md](docs/limits.md) الحدود كاملة.

## Janus وPhantom

Phantom هو الإطار: عميل بروتوكول Wayland، وإدارة النافذة والسطح، وجهاز Vulkan وسلسلة التبديل، وأطلس المحارف والنصوص، وأدوات الواجهة الفورية، وبدائيات PTY وVT والشبكة. أما Janus فهو التطبيق: قائمة اللوحات، والتركيز، وشريط التبويبات، واختيار السمة، وسياسة التحديد والحافظة، ودلالات المفاتيح، وصدفة البدء.

Phantom حزمة Zig مثبَّتة في `build.zig.zon`. ليست نسخة شقيقة ولا مكتبة مشتركة ولا خدمة وقت تشغيل. يجلب Zig أرشيف الإصدار ويُدمج الوحدات في الملف التنفيذي. لا شيء يثبّت Phantom، أو يربط مكتبة Phantom، أو يشغّل خدمة Phantom، أو يقرأ شجرة ملفات Phantom وقت التشغيل. تفرض خطوة البناء `standalone` هذا الشرط الأخير.

```zig
.phantom = .{
    .url = "https://github.com/Sifr-Dev/Phantom/releases/download/v0.3.0-rc.2/phantom-0.3.0-rc.2.tar.gz",
    .hash = "phantom-0.3.0-rc.2-MNCQvOmVFABVrRk5Rjw5ZFdWkHvMFWRoclPjgQHBKD1w",
},
```

الأرشيف غير قابل للتغيير ومثبَّت بالبصمة، لذلك يستهلك البناء بايتات الإطار التي نُشرت، لا ما كان فرع يحتويه في يوم من الأيام.

```zig
const phantom = b.dependency("phantom", .{ .target = target, .optimize = optimize });
const term = phantom.module("phantom-term");
```

تعيد وحدة `phantom-term` تصدير وقت التشغيل الأساسي ووحدات الإدخال والواجهة وPTY وVT والشبكة. يستورد Janus هذه الوحدة الواحدة ويبني فوقها شيفرة التطبيق.

Janus ليس Nebula. Nebula منتج المُضاعِف والمحرّك المنفصل. يفتح Janus لوحاته مباشرة ولا يستخدم Nebula وقت التشغيل.

## ما يفعله

- **لوحات PTY كتبويبات.** يبدأ `Ctrl+T` الصدفة `$SHELL` أو المسار الممرَّر مع `--shell`، ويغلق `Ctrl+W` اللوحة المركَّز عليها، ويدوّر `Ctrl+Tab` بين اللوحات. يعمل كل ابن في عمليته الخاصة على PTY جديدة، وتملك لوحته محلّل VT وشبكة خلايا حيّين.
- **تسليم دقيق للمفاتيح.** يصل Esc المجرّد إلى الابن المركَّز كـ `0x1b`، ويصل Alt+Esc كـ `ESC ESC`، ويستقبل الابن الذي يفعّل بروتوكول لوحة مفاتيح kitty الصيغة المرمّزة. اختصارات Janus مقيَّدة بالمُعدِّلات حتى لا تسرق المفاتيح من Vim أو readline.
- **سجل تمرير وتحديد.** تحتفظ كل لوحة بحلقة من 10,000 سطر. تُمرّر العجلة السجل، ويسحب المؤشر لتحديد الخلايا ويُنسخ عند الإفلات، وينسخ `Ctrl+Shift+C` ويلصق `Ctrl+Shift+V`.
- **رسم على GPU مع مسار برمجي.** يحوّل Phantom مربّعات Janus إلى بكسلات عبر Vulkan عند توفر ICD وسلسلة تبديل، وعبر الذاكرة المشتركة في غير ذلك. يطبع التشغيل المحدود `render path = vulkan-wsi` على مسار GPU أو `render path = software-shm` مع `PHANTOM_FORCE_SOFTWARE=1`. تأتي ثلاث سمات لونية داخل الملف التنفيذي.
- **ملف تنفيذي مستقل.** يثبّت `zig build dist` الملف `zig-out/bin/janus`. يُظهر `ldd` المكتبات libm وlibc ومحمّل ELF فقط: عميل بروتوكول Wayland مُدمج في الملف، وتُحمَّل libvulkan بـ `dlopen` عند استخدام مسار GPU.
- **خط مضمَّن.** الخط الافتراضي (Instrument Sans، برخصة SIL Open Font License) مُدمج في الملف التنفيذي، فلا حاجة إلى خط من النظام.
- **واجهة سطر أوامر صغيرة.** يختار `--shell PATH` صدفة البدء، ويطبع `--help` و`--version` الاستخدام والإصدار.

## البناء والبدء السريع

المتطلبات: Zig 0.17.1، وهو الإصدار المثبَّت في `minimum_zig_version` وفي CI، وLinux على x86_64، ومدير تركيبات Wayland، وICD لـ Vulkan أو المسار البرمجي. لا تحتاج الاختبارات إلى شاشة أو مدير تركيبات أو GPU.

من نسخة محلية من هذا المستودع:

```sh
zig build
zig build test --summary all
zig build dist -Doptimize=ReleaseSafe
./zig-out/bin/janus --version
PHANTOM_MAX_FRAMES=60 ./zig-out/bin/janus
```

يجلب البناء الأول حزمة Phantom المثبَّتة ويبنيها، ولا حاجة إلى نسخة Phantom محلية. يفتح الأمر الأخير نافذة على جلسة Wayland الحالية، ويشغّل صدفة، ويخرج بعد 60 إطارًا معروضًا. أزل `PHANTOM_MAX_FRAMES` للاستخدام التفاعلي المعتاد، وأضف `PHANTOM_FORCE_SOFTWARE=1` لتجربة المسار البرمجي. يستخدم Janus المتغيّر `$SHELL` ثم `/bin/sh`، ما لم يسمِّ `--shell` برنامجًا آخر.

## التحقق

في 2 ديسمبر 2026، على معالج Ryzen 7 7435HS مع بطاقة RTX 4060 Laptop GPU، وجلسة Wayland، وZig 0.17.1، خرجت الأوامر `zig build` وبناء ReleaseSafe و`zig build dist` و`zig build standalone` بالرمز 0. وأبلغ `zig build test --summary all` عن نجاح **19 من 19 اختبارًا**: اختباران لتطبيق في `tests/app_test.zig` و17 اختبار إدخال في `tests/input_test.zig`. ووصل تشغيلا الدخان، على GPU وعلى المسار البرمجي، إلى `WAYLAND_PROTOCOL_OK frames=60` وخرجا بالرمز 0.

توجد القائمة الكاملة والمخرجات المرصودة والمناطق غير المغطّاة في [docs/verification.md](docs/verification.md).

## البنية

تستنزف حلقة الإطارات مخرجات طرفية كل لوحة، وتغذّي البايتات محلّل VT الخاص بها، وتبني الخلفية وشريط التبويبات والتحديد والشبكة المركَّزة كمربّعات، ثم تسلّم قائمة المربّعات إلى Phantom للعرض. يشرح [docs/architecture.md](docs/architecture.md) نموذج العملية ومعالجة PTY ودورة حياة اللوحة ومسار GPU.

```text
src/main.zig      نقطة الدخول، وسائط سطر الأوامر، خيارات وقت التشغيل
src/app.zig       مجموعة اللوحات، التركيز، التشغيل، الإغلاق، استنزاف الإطار
src/pane.zig      عملية ابن واحدة على PTY، محلّل VT واحد، شبكة واحدة
src/frame.zig     الاستنزاف، تعليق mode 2026، الواجهة، التحديد، مربّعات المحارف
src/input.zig     ترجمة المفاتيح، الاختصارات، اللصق، تغيير الحجم، الفأرة
src/select.zig    اختبار إصابة الخلايا، نص التحديد، النسخ، إبراز التحديد
src/bench.zig     حساب الإطارات
src/util.zig      البحث عن $SHELL وقراءة RSS
tests/            مجموعتا دورة حياة التطبيق وأمانة الإدخال
```

النسخ العربية من صفحات المعمارية والتحقق والحدود في
[docs/ar/](docs/ar/architecture.md).

## لوحة المفاتيح

Esc مفتاح طرفية، وليس اختصارًا في Janus. يُكتب Esc المجرّد إلى PTY الابن المركَّز كـ `0x1b`، أو كـ `CSI 27u` عندما يكون الابن قد فعّل بروتوكول لوحة مفاتيح kitty. إجراءات Janus مقيَّدة بالمُعدِّلات:

| الاختصار | الإجراء |
| --- | --- |
| `Ctrl+Shift+Q` | إنهاء Janus |
| `Ctrl+T` | لوحة جديدة |
| `Ctrl+W` | إغلاق اللوحة |
| `Ctrl+Tab` / `Ctrl+Shift+Tab` | تدوير اللوحات |
| `Ctrl+Shift+C` / `Ctrl+Shift+V` | نسخ التحديد / لصق |
| `Ctrl+Shift+End` | الانتقال إلى المخرجات الحيّة |
| عجلة الفأرة | سجل التمرير |
| السحب للتحديد | نسخ التحديد عند الإفلات |

## ما لا يفعله

- يعمل Janus على Linux مع Wayland فقط. لا توجد واجهة X11 ولا دعم لـ macOS أو Windows.
- اللوحات تبويبات. لا توجد لوحات مقسّمة أو تخطيطات مبلّطة أو نوافذ عائمة.
- لا يوجد فصل للجلسة أو استعادتها أو تحكّم عن بعد أو خدمة مُضاعِف.
- لا يوجد ملف إعدادات أو إعادة ربط للمفاتيح أو اختيار للخط. يقبل `--shell` مسار برنامج فقط، دون وسائط.
- لا تستقبل البرامج الابنة تقارير الفأرة. تُمرّر العجلة سجل Janus دائمًا، وتُستخدم النقرات للتحديد وإجراءات القائمة.
- الرسم وتغيير الحجم والتحديد ونقل الحافظة واللصق وسير عمل الواجهة خارج مجموعة الاختبارات الآلية.
- Janus غير محزَّم وغير صادر. يُبنى من المصدر.

يغطّي [docs/limits.md](docs/limits.md) دعم المنصات وتوافق الطرفية والحدود المتبقية.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://sifr.is-a.dev/p/janus/">Janus</a> · part of <a href="https://sifr.is-a.dev">Sifr</a></sub></p>

## الترخيص

MIT. حقوق النشر (c) 2026 Mohamed Salahy. راجع [LICENSE](LICENSE).

</div>
