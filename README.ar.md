<div dir="rtl" align="right">

# Janus

**طرفية أصلية للرسوميات مبنية على Phantom، بلوحات PTY تعيش داخل عملية التطبيق.**

<img src="assets/negative-mark.svg" alt="Negative" width="64" height="64">

[English](README.md) | **العربية**

<p>
  <a href="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Zig 0.17.1" src="https://img.shields.io/badge/ZIG-0.17.1-ffb86b?logo=zig&logoColor=white">
  <img alt="Tests: 19 passing" src="https://img.shields.io/badge/TESTS-19_PASSING-39c5cf">
  <img alt="License: MIT" src="https://img.shields.io/badge/LICENSE-MIT-2ea043">
</p>

> **اعتمادية الإطار:** Phantom (`Sifr-Dev/Phantom`)، يُستهلك كحزمة وقت بناء
> مثبَّتة في `build.zig.zon` عند الالتزام `cfc3684` (Phantom 0.2.0). تُدمج وحدات
> الإطار في الملف التنفيذي؛ لا شيء يثبّت Phantom أو يربطه أو يشغّله وقت التشغيل.
> اسم التطبيق ومعرّف المستودع لم يتغيّرا.

## ما هو Janus

Janus طرفية أصلية لـ Linux. كل لوحة تُشغّل PTY حقيقيًا وتملك محلّل VT وشبكة
خلايا خاصة بها؛ لا توجد خدمة طرفية خلفية (daemon) ولا عملية محرّك مُضاعِف
(multiplexer). تُرسَم واجهة المستخدم كمربّعات GPU عبر إطار Phantom، مع مسار
تركيب برمجي احتياطي.

Janus ليس Nebula. Nebula هو منتج المُضاعِف/المحرّك المنفصل؛ يفتح Janus اللوحات
مباشرة ولا يحتاج Nebula وقت التشغيل.

## القدرات الحالية

- **لوحات PTY داخل العملية**: `src/pane.zig` (تشغيل، قراءة، كتابة، تغيير
  الحجم، إغلاق)، مغطّاة بـ `zig build test` (`JANUS_PANE_SPAWN`،
  `JANUS_PANE_CLOSED` في `tests/app_test.zig`).
- **إنشاء اللوحات وتدوير التركيز وإغلاقها**: `src/app.zig`؛
  `tests/app_test.zig` يؤكّد ترتيب التركيز والإغلاق.
- **أمانة تامة في تمرير المفاتيح إلى PTY**: `tests/input_test.zig` (17
  اختبارًا) يفحص البايتات التي يستقبلها الابن، بما في ذلك اختبارات PTY حقيقية.
  أي مفتاح يُبتلع يُفشل البناء.
- **سجل تمرير (scrollback) وتحديد بالسحب ونسخ إلى الحافظة**: `src/select.zig`،
  `src/input.zig`؛ النسخ عند الإفلات بعد السحب، ومساري `Ctrl+Shift+C` /
  `Ctrl+Shift+V`.
- **رسم عبر GPU مع مسار برمجي احتياطي**: `src/frame.zig`؛ تشغيل محدود يطبع
  `render path = software-shm` أو `vulkan-gpu-ui` و`WAYLAND_PROTOCOL_OK frames=60`.
- **ملف تنفيذي مستقل**: `zig build dist` يثبّت `zig-out/bin/janus`؛ ويُظهر `ldd`
  محمّل C وlibc فقط، مع تحميل Wayland عبر `dlopen()` وقت التشغيل.
- **خط مضمَّن**: الخط الافتراضي ورخصته OFL مُدمجان في الملف التنفيذي؛ لا حاجة
  إلى خط من النظام.

## البدء السريع

```sh
git clone https://github.com/Sifr-Dev/janus.git janus
cd janus
zig build                       # يجلب Phantom من الالتزام المثبَّت في build.zig.zon
zig build dist -Doptimize=ReleaseSafe
./zig-out/bin/janus [--shell /path/to/shell]
```

المتطلبات: Zig 0.17.1، ومدير تركيبات Wayland، وICD لـ Vulkan أو المسار البرمجي.
لا تحتاج الاختبارات إلى شاشة أو مدير تركيبات أو GPU. ولا حاجة إلى نسخة Phantom
محلية أو تثبيت: `zig build` يجلب الحزمة المثبَّتة.

## اعتمادية Phantom

Phantom حزمة Zig لوقت البناء، لا نسخة شقيقة ولا وقت تشغيل. يثبّت `build.zig.zon`
الالتزام الصادر:

```zig
.phantom = .{
    .url = "git+https://github.com/Sifr-Dev/Phantom#cfc3684d99c967220ff4cf9d0cdb9874833bc878",
    .hash = "phantom-0.2.0-MNCQvL0SEQC4TRxD0xep3cPDqch8lXQxxq7cygW6dH9G",
},
```

صيغة `git+https` مقصودة: النسخة المحلية تضع `build.zig.zon` في جذر الحزمة، بينما
تنزيل GitHub بصيغة `archive/<sha>.tar.gz` يلفّ كل شيء في مجلد `Phantom-<sha>/`،
وهو ما يعتبره Zig حزمة بلا بيان (manifest).

يستهلك `build.zig` الاعتمادية عبر رسم الحزم:

```zig
const phantom = b.dependency("phantom", .{ .target = target, .optimize = optimize });
const term = phantom.module("phantom-term"); // وكذلك: "phantom", "phantom-audio"
```

يستورد Janus وحدة `phantom-term`، التي تعيد تصدير وحدات وقت التشغيل والإدخال
وواجهة المستخدم الأساسية. تُدمج الوحدات في `janus`؛ ويُظهر `ldd` libc وlibm
ومحمّل ELF فقط (`zig build standalone` يفرض ذلك).

للتطوير المحلي مقابل نسخة Phantom غير المُحزَّمة، تجاوز الاعتمادية مؤقتًا، ولا
تُثبّتها في المستودع:

```sh
zig fetch --save=phantom ../Phantom
zig build && zig build test
git checkout build.zig.zon      # استعادة الاعتمادية المثبَّتة
```

تشغيل دخاني محدود على جلسة Wayland قائمة:

```sh
PHANTOM_MAX_FRAMES=60 PHANTOM_FORCE_SOFTWARE=1 ./zig-out/bin/janus
```

## التحقق

شُغِّل على العتاد التالي (Ryzen 7 7435HS، RTX 4060 Laptop، Wayland، Zig 0.17.1):

```sh
zig build
zig build test --summary all
zig build -Doptimize=ReleaseSafe
zig build standalone            # إثبات ldd/NEEDED: مكتبات النظام فقط
```

النتيجة: البناء وبناء الإصدار يخرجان بالرمز 0، و`zig build test` يخرج بالرمز 0
مع **19 اختبارًا ناجحًا**: اختباران في `tests/app_test.zig` و17 في `tests/input_test.zig`.
والتشغيل المحدود أعلاه يخرج بالرمز 0 بعد 60 إطارًا على المسار البرمجي، ويُشغّل
صدفة حقيقية ويبلّغ `rss_kb=27456`.

## البنية

```text
src/main.zig      نقطة الدخول، وسائط سطر الأوامر، وتوصيل حلقة الإطارات
src/app.zig       مجموعة اللوحات، والتركيز، والتخطيط، ودورة الحياة
src/pane.zig      تشغيل PTY وقراءته وكتابته وتغيير حجمه وإغلاقه، وحالة VT لكل لوحة
src/frame.zig     تحويل الشبكات والتحديد إلى مربّعات رسم Phantom
src/input.zig     ترجمة المفاتيح، والاختصارات، واللصق، وإفلات الملفات
src/select.zig    اختبار إصابة الخلايا، ونطاق التحديد، والنسخ إلى الحافظة
tests/            مجموعات دورة حياة التطبيق وأمانة الإدخال
```

## دلالات لوحة المفاتيح

Esc مفتاح طرفية، وليس اختصارًا في Janus: يُكتب Esc المجرّد إلى PTY الابن المركَّز
عليه كـ `0x1b` (أو `CSI 27u` عندما يكون الابن قد فعّل بروتوكول لوحة مفاتيح
kitty). إجراءات Janus مقيَّدة بالمُعدِّلات:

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

## القيود

- لا توجد مجموعة اختبارات انحدار آلية للرسم وسير العمل التفاعلي؛ تغطّي
  الاختبارات حالة اللوحات وبايتات المفاتيح، لا البكسلات ولا جلسة واجهة مُدارة.
- قيست مقاييس الخط وعرض الطرفية على مدير تركيبات واحد وشاشة واحدة.
- لا توجد حزم توزيع بعد؛ يُبنى الملف التنفيذي من المصدر.
- سلوك قارئ الشاشة وإمكانية الوصول غير مُنفَّذ وغير مُدَّعى.
- لا صيغة ملف إعدادات؛ رايات واختصارات ثابتة فقط.

## خطة العمل (غير مُنفَّذة)

- تغطية انحدار تفاعلية على مستوى الرسم.
- التحقق من الخط والعرض عبر مديري تركيبات مختلفين.
- حزم توزيع وملفات إصدار موقَّعة.
- صيغة إعدادات موثّقة ودعم لإمكانية الوصول.

## الترخيص

MIT، راجع `LICENSE`.

[النسخة الإنجليزية](README.md)

</div>
