<div dir="rtl" align="right">

# التحقق

[English](../verification.md) | **العربية**

يسجّل هذا المستند ما تغطيه المجموعة الآلية، والأدلة المجموعة من بناء حقيقي، والمناطق التي لا تغطية آلية لها.

## البيئة

أُخذت القياسات أدناه في 2 ديسمبر 2026:

| العنصر | القيمة |
| --- | --- |
| المعالج | AMD Ryzen 7 7435HS، 16 خيطاً |
| GPU | NVIDIA GeForce RTX 4060 Laptop GPU |
| الجلسة | Wayland |
| النواة | 7.3.6-zen1-1-zen |
| Zig | 0.17.1 |

## الأوامر والنتائج

من جذر المستودع:

```sh
zig build
zig build test --summary all
zig build -Doptimize=ReleaseSafe
zig build dist -Doptimize=ReleaseSafe
zig build standalone
```

المرصود:

- خرج `zig build` بالرمز 0.
- خرج `zig build test --summary all` بالرمز 0 مع `Build Summary: 5/5 steps succeeded; 19/19 tests passed`. شغّل ملف التطبيق 2 اختبار في 36 ms؛ وشغّل ملف الإدخال 17 اختباراً في 378 ms.
- خرج `zig build -Doptimize=ReleaseSafe` بالرمز 0.
- خرج `zig build dist -Doptimize=ReleaseSafe` بالرمز 0 وثبّت `zig-out/bin/janus` بحجم 5.6 MB.
- خرج `zig build standalone` بالرمز 0 وطبع `STANDALONE_OK: system libraries only, no Phantom at runtime`.

يبلّغ فحص الاستقلال بما يلي:

```text
ldd:  linux-vdso.so.1
ldd:  libm.so.6
ldd:  libc.so.6
ldd:  /lib64/ld-linux-x86-64.so.2
NEEDED libm.so.6
NEEDED libc.so.6
NEEDED ld-linux-x86-64.so.2
```

لا تظهر مكتبة Wayland ولا مكتبة Vulkan، لأن عميل Wayland مترجَم داخل الملف وتُحمَّل Vulkan بـ `dlopen` فقط عند استخدام مسار GPU.

جُرّبت مسارات سطر الأوامر أيضاً:

```sh
./zig-out/bin/janus --version
./zig-out/bin/janus --help
./zig-out/bin/janus --shell
```

طبع `--version` النص `janus 0.1.0` وخرج بالرمز 0. وطبع `--help` قائمة الخيارات وجدول الاختصارات وخرج بالرمز 0. وطبع `--shell` بلا قيمة `janus: --shell requires a path` وخرج بالرمز 2.

## تشغيلات دخانية

استخدم التشغيلان جلسة Wayland حقيقية وابناً صدفة حقيقياً، وخرجا بالرمز 0 بعد سقف الإطارات:

```sh
PHANTOM_MAX_FRAMES=60 ./zig-out/bin/janus
PHANTOM_MAX_FRAMES=60 PHANTOM_FORCE_SOFTWARE=1 ./zig-out/bin/janus
```

خرج مسار GPU من أحد التشغيلين:

```text
phantom: scale=1 fractional=false (opts 1120x700 -> 1120x700 device px)
phantom: WSI swapchain active (944x1026 format 37)
phantom: render path = vulkan-wsi
JANUS_PANE_SPAWN id=1 cmd=/usr/bin/fish cols=100 rows=30
phantom: WAYLAND_PROTOCOL_OK frames=60
JANUS_EXIT frames=61 total_onframe_ms=3.0 rss_kb=190200 bytes_in=83
```

خرج المسار البرمجي من أحد التشغيلين:

```text
phantom: scale=1 fractional=false (opts 1120x700 -> 1120x700 device px)
phantom: render path = software-shm
JANUS_PANE_SPAWN id=1 cmd=/usr/bin/fish cols=100 rows=30
phantom: WAYLAND_PROTOCOL_OK frames=60
JANUS_EXIT frames=61 total_onframe_ms=4.3 rss_kb=24296 bytes_in=83
```

يبلّغ عدّاد البروتوكول عن 60 إطاراً معروضاً؛ ويحسب عدّاد الإغلاق إطاراً تطبيقياً إضافياً لوحظ فيه السقف. يتفاوت RSS والتوقيت بين التشغيلات وبين مساري GPU والبرمجي، فهذه الأسطر دليل على أن المسارين يبدآن ويقرآن من ابن ويعرضان ويغلقان، لا أرقام أداء.

## جرد الاختبارات

يشغّل `zig build test` ملفَّي اختبار مستقلين، وكلاهما مبني بوحدة `phantom-term` المثبَّتة.

### `tests/app_test.zig`: 2 اختبار

1. `Janus creates and closes a real pane without a display or engine` ينشئ `/bin/sh -c "printf JANUS_TEST_OUTPUT; sleep 1"`، ويستنزف PTY حتى تصل بايتات، ويتحقق من وجود اللوحة والشبكة، ويغلق اللوحة، ويتحقق من أن القائمة فارغة.
2. `focus cycles across panes and closing one preserves a valid focus` ينشئ صدفة اثنتين، ويدوّر التركيز، ويغلق اللوحات واحدة واحدة، ويتحقق من أن فهرس التركيز ومؤشر الشبكة يبقيان صالحين.

### `tests/input_test.zig`: 17 اختباراً

ترجمة نقية، 9 اختبارات:

1. `plain Esc forwards 0x1b to the child instead of quitting or scrolling`
2. `Esc still forwards and never quits while the view is scrolled up`
3. `Alt+Esc forwards the xterm ESC ESC sequence`
4. `Ctrl+Shift+Q is the documented quit chord and writes nothing to the child`
5. `Ctrl+Shift+Q quits even when the child enabled kitty enhancement`
6. `Ctrl+Shift+End replaces Esc as the jump-to-live shortcut`
7. `kitty-enabled child receives Esc as CSI 27u`
8. `existing navigation and Ctrl shortcuts keep their bytes`
9. `key release without kitty event types is not forwarded twice`

تكامل PTY حقيقي، 8 اختبارات:

1. `PTY: a lone Esc reaches the child as exactly one 0x1b byte`
2. `PTY: Esc while scrolled up is forwarded, not consumed for scroll-to-bottom`
3. `PTY: Vim-style Esc then :q<Enter> arrives byte-exact`
4. `PTY: Alt+Esc delivers the two-byte ESC ESC prefix`
5. `PTY: Ctrl+Shift+Q does not reach the child and reports quit once`
6. `PTY: kitty-enabled child receives Esc on the wire as CSI 27u`
7. `PTY: quitting still works after Esc, so the terminal is not wedged`
8. `PTY: a child that only advances on Esc actually advances`

يشغّل منصب التكامل ابناً ينفّذ `stty raw -echo` ثم `od -An -tx1 -v -w1`، ويطبع `READY`، ويبلّغ عن كل بايت يستقبله بسطر ست عشري. تغذّي الاختبارات المفاتيح عبر `input.handleKey`، وهو المسار نفسه الذي يستخدمه التطبيق الجاري، وتؤكد البايتات السداسية العشرية الدقيقة التي تصل إلى الابن. واختبار واحد سلوكي لا بايتي: ينتظر الابن بايتاً خاماً واحداً ويطبع `ESCAPED_OK` فقط عندما يكون ذلك البايت `0x1b`.

## ما تثبته الاختبارات

- يمكن إنشاء لوحة على PTY حقيقية واستنزافها وإغلاقها بلا شاشة أو مدير تركيب أو GPU.
- عمليات التركيز والإغلاق تحافظ على لوحة مركَّزة صالحة.
- لا يستهلك Janus مفتاح Esc أبداً، بما في ذلك أثناء تمرير العرض للخلف، وتحت بروتوكول kitty، وبعد مفتاح آخر.
- اختصارات التطبيق الموثّقة لا تسرّب بايتات إلى الابن، ويبقى `Ctrl+Shift+Q` يعمل عند تفعيل تحسين kitty.
- التنقل وEnter وBackspace وTab وCtrl+حرف وAlt+حرف تنتج بايتات الطرفية المتوقعة.
- لا تتكرر إفلاتات المفاتيح إلى الأبناء الذين لم يتفاوضوا على أنواع أحداث kitty.
- الابن الذي ينتظر Esc يستقبله على السلك ويستطيع المتابعة.

## ما لا يُغطّى

- **البكسلات والعرض.** لا اختبار صورة ذهبية ولا لقطة شاشة ولا قراءة عكسية من GPU. ومسارات Vulkan WSI وVulkan-over-shm والبرمجي تُجرَّب فقط بتشغيلات الدخان اليدوية أعلاه.
- **التفاعل مع مدير التركيبات.** تخطيط لوحة المفاتيح، وتكرار المفاتيح، وتغيّرات التركيز، وأحداث IME، وإغلاق النافذة، وملكية الحافظة يتولاها Phantom ولا تُقاد في الاختبارات. ويُهمل Janus حدث `ime` كلياً.
- **التحديد والحافظة.** اختبار إصابة الخلية، واستخراج نص التحديد، ومربّعات الإبراز، ونقل جهاز بيانات Wayland بلا اختبار آلي.
- **اللصق.** اللصق بين القوسين واللصق العادي ومسار إفلات الملفات غير مُختبَرة.
- **تغيير الحجم.** استدعاء `TIOCSWINSZ`، وتسليم `SIGWINCH` إلى الابن، وإعادة تدفّق الشبكة، وفقدان سجل التمرير عند تغيير الحجم غير مُختبَرة.
- **هيكل الواجهة.** شريط التبويبات وزر السمة وزر اللوحة الجديدة وشريط الحالة وقائمة السياق بلا اختبار.
- **توجيه المفاتيح بين اللوحات.** يُختبر تدوير التركيز مباشرة على `App`، وتُختبر ترجمة `Ctrl+Tab` كإجراء، لكن الاثنين لا يُختبران معاً عبر `onEvent`.
- **التحقق من سطر الأوامر.** فُحص `--shell` و`--help` و`--version` ومسار الوسيط المجهول يدوياً، لا بالمجموعة.
- **مطابقة VT.** لا مجموعة بنمط `vttest` ولا تهشير للمحلّل. تستخدم الاختبارات خرج أسطر بسيطاً؛ ولا يُؤكَّد ألوان SGR ولا الشاشة البديلة ولا مناطق التمرير ولا المحارف العريضة ولا التسلسلات التالفة.
- **خروج الابن.** تغلق المجموعة لوحات حية لكنها لا تؤكد ما يحدث للوحة بعد خروج ابنها من تلقاء نفسه.
- **الأداء والذاكرة.** `JANUS_BENCH` و`JANUS_EXIT` خرج تشخيصي. ولا شيء يُفشل بناءً على تراجع في التوقيت أو RSS.
- **الربط المستقل.** `zig build standalone` خطوة منفصلة، ليست جزءاً من `zig build test`. ويشغّلها التكامل المستمر بعد بناء الإصدار.
- **التسريبات في جلسة رسومية.** يفحص مخصِّص الاختبار مسارات الاختبار فقط. لا فحص تسريب أو موارد لجلسة تفاعلية طويلة.

## التكامل المستمر

يعمل `.github/workflows/ci.yml` على `ubuntu-24.04`، وينزّل Zig 0.17.1 بفحص SHA-256، ثم يشغّل `zig build` و`zig build test --summary all` و`zig build -Doptimize=ReleaseSafe` و`zig build standalone`. ولا يملك المنفّذ مدير تركيب Wayland، فيثبت التكامل المستمر البناء بلا عرض والمجموعة وفحص الربط. ولا يشغّل أوامر الدخان لأنها تحتاج جلسة حية.

تفترض المجموعة أيضاً وجود `/bin/sh` متوافق مع POSIX مع `stty` و`od` و`dd` و`tr` و`sleep`. وهذه موجودة في صورة التكامل المستمر وعلى مضيف التحقق. وسلوك coreutils أو صدفة مختلفة ليس جزءاً من مصفوفة الاختبار.

</div>
