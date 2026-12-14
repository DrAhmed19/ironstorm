# عاصفة الحديد (IronStorm) — ملاحظات لـClaude

## اللعبة
استراتيجية ثلاثية الأبعاد بكاميرا مائلة (مزيج Company of Heroes 3 وMen of War: Assault Squad 2)، Godot 4.4.1، أندرويد (Poco X7 Pro) + ويندوز.
الأطوار: معركة سريعة (3 صعوبات)، قصة (معركة بيجي: الفرقة الذهبية ضد داعش)، الصمود (لسه).

## طريقة الشغل (من 0.13.1)
- شغلة وحدة لحد ما تكمل وتنظف، وتنجرب بـ«معركة تجربة» (D.mode="test") داخل اللعبة. المستخدم ما يريد مختبر منفصل ولا تطبيق منفصل (انحذف بـ232bb4c).
- خلصت: الجندي (0.14.0)، مسكة السلاح (0.15.0)، الآر بي جي (0.16.0)، السكنات وداعش (0.17.0).
- ما نرفع تحديث لـmain إلا لما الشغلة تخلص. dev للشغل اليومي.
- كل شي بصري يتفحص بصور (3 زوايا على الأقل) قبل التسليم.
- الردود بالعراقي، قصيرة. المستخدم ما يشغّل أوامر بنفسه.

## البناء والتحديث
- `.github/workflows/build.yml`: push على main → APK + EXE بـRelease `v<version>`، والتحديث يوصل داخل اللعبة (`scripts/updater.gd`).
- قبل كل رفع: ارفع `config/version` بـproject.godot و`version/code` + `version/name` بـexport_presets.cfg، وأضف للـCHANGELOG.
- مفتاح التوقيع بكاش Actions (`keepalive.yml` يحافظ عليه).

## الأصول (مهم)
- المستودع عام. ملفات ميكسامو والحزم ما تنرفع هنا أبداً.
- تجي وقت البناء من المكتبة الخاصة `DrAhmed19/mixamo-library` (سر `MIXAMO_TOKEN`، sparse checkout) لمجلد `private/` (بـ.gitignore).
- محلياً: انسخ نفس الملفات لـ`private/` حتى تجرب. قائمة الملفات بخطوة «Mixamo assets» بالـworkflow.
- اقرأ CLAUDE.md مال المكتبة قبل ما تنزل شي. حركات جديدة: `mixamo-app/tools/mixamo_dl.py`. OpenGameArt: `oga_fetch.py`.
- Blender يشتغل بالسحابة: `pip install --break-system-packages bpy` (Blender 5.3).

## الكود (scripts/)
- `defs.gd` كل الأرقام. `game.gd` المعركة. `squad.gd` / `soldier.gd` / `structure.gd` الوحدات.
- `ai.gd` العدو (passive للمهمات). `baiji.gd` مهمة بيجي. `map.gd` + `scenery.gd` الخريطة.
- `character.gd` جندي Swat + حركاته + صبغ اللبس (شيدر). `assets.gd` الحزم (دبابة، جيب، بنادق، أرض، سماء، أصوات).
- `meshkit.gd` دمج المجسمات (رسمة وحدة لكل نوع) + RPG-7 و M2 المرسومة.
- `ui.gd` الواجهة، `input.gd` اللمس، `fx.gd` المؤثرات والأصوات، `cam.gd` الكاميرا.

## الأسلحة (مهم — لا ترجع للطريقة القديمة)
- `scripts/gunrig.gd` (SkeletonModifier3D): السلاح مثبّت بالإيد اليمنى بـsocket محسوب مرة وحدة من آخر صورة لحركة `fire` (العصا المعيارية: المقبض بالأصل، الواقية (0,0.04,-0.30)، السبطانة -Z)، واليسرى IK لنقطة الواقية. mode: 0 يمين+يسار، 1 يمين بس (تعبئة/إصابة)، 2 يسار (رمي)، 3 طايح.
- الأسلحة: `private/packs/wpn/<id>.glb` + `points.json` (grip/fore/muzzle بحجم حقيقي) من `_packs/weapons/ironstorm` بالمكتبة. سلاح جديد: طبّعه بـBlender (`/home/claude/work/norm.py` + `export.py`)، وحدد النقاط بصورة مقاسة، وارسم النقاط فوگ الموديل للتأكد.
- فرقة الآر بي جي: بندقية بالإيد والآر بي جي على الظهر (`Char.BACK_RPG/BACK_RIFLE`)، يبدّل لما الهدف آلية (`soldier._rpg_tick`). القاذف والرأس ملفين (`rpg7.glb` + `rpg7_rocket.glb`)، و`lift` بـpoints.json يرفعه للكتف (IK لليمين).
- السكنات: أطلس Swat_0 (1024). سكنات المستخدم بـ`character/skins/` (golden, swat, police, pmf, army, erd, commando, peshmerga, border, grey؛ أسماؤها بـ`ui.FACTION`). الفرقة تكدر تكون مختلطة: `squad.roles` وكل جندي `role` + `wd` (سلاحه من D.SQUADS)؛ بالتجربة كلها `TEST_ROLES`. `Char.skin_names[side]` افتراضي، وكل فرقة تكدر تاخذ سكن خاص (`squad.skin` → `Char.make(..., skin)`؛ `spawn_at(..., skin)`). دليل الأماكن: ظهر الدرع = مكان SWAT، صدر الدرع حول فتحة الرقبة، علم الكتف أعلى قطعة الأكمام (تحت يسار الأطلس)، القطعة المقوّسة فوگ يسار = الخوذة.
- داعش: جسم `Leonard.fbx` (ميكسامو، بادئة عظام mixamorig9_ → `Char.lib_for(prefix)` تنسخ الحركات بالبادئة، و`GunRig.sockets` لكل هيكل). سكن المستخدم `skins/isis.png` (نفس ترتيب Leonard_0) + عدة Blender بـ`character/gear/{wrap,rig,belt}.glb` (سكربتها `gear_build.py` بالمكتبة، مربوطة بعظام Head/Spine2/Hips بـ`_gear`). صور Leonard مصغّرة 1024 بالمكتبة (Godot ما يكتب فوگها).
- القرار: لا علم ولا شعار لداعش باللعبة.
- داعش من 0.18.3: جسم Swat (`Char.INS_SWAT`) + سكنات المستخدم `skins/isis2.png` (أطلس Swat_0) و`isis2_face.png` (أطلس Swat_1، يتقرا بـ`_tinted`). تعديلات الشكل كلها وقت التحميل بـGodot (لا Blender): `_hidden()` يخفي سطح الخوذة/النظارة بـSoldier_head، `_puff_head` ينفخ قماش اللثام 8mm (الأماكن الغامقة بصورة الوجه)، `_turban` حلقتين Torus على عظمة Head، `_afghan` يشيل حافظة الفخذ (قطع صغيرة) ويسطّح واقي الركبة لنصف قطر البنطرون ويوسع البنطرون ويلصق لوح الظهر. واقي الركبة UV عند (0.64-0.75, 0.88-0.98) انرسم بقماش البنطرون. Leonard وموديل Tripo (`USE_INS2`) مطفيين.
- داعش من 0.18.1: موديل المستخدم (`character/Insurgent_mesh.res` + `_skin.res`) على هيكل Leonard (`Char._swap_body`). البناء: `tools/rig_tm.py` (Blender: ملاءمة + أوزان أقرب جار + UV قدام/ورا) → `build_body.gd` (Godot) بالمكتبة `ironstorm/character/tools/`. الأطلس `skins/ins2.png` 2048x1024: يسار قدام، يمين ورا (`mktex.py قدام.jpg out.png [ورا.jpg]` يقص على الشكل تلقائياً). لا تستورد FBX ميكسامو بـBlender وتصدّره (يقلب اتجاه العظام).
- من 0.19.0: AK و RPK من Ak trio pack (CC-BY 3.0، الشكر بـREADME وCHANGELOG) بسكنات المستخدم (جمني)، والـM4 من 0.21.3 موديل nisu (CC0) مخفف 50% بمادة وحدة (`src/slim.py`). الرشاش = `rpk` (`kind == "mg"`). البناء والمصادر بـ`_packs/weapons/ironstorm/src/` بالمكتبة. سكن جديد من جمني: يطلع 2048 ومزحوح شوية — `fix.py` بنفس المجلد يرقّع الفراغات وينزله 1024.
- من 0.20.0: `Char.RIFLE_OF` بندقية كل قوة (m4/ak47/aks)، و`Char._apply_look` يبدّل صورة مادة السلاح حسب السكن من `private/packs/wpn/looks/<ak|rpk|m4|rpg>_<سكن>.jpg` (ak يغطي ak47 وaks). الصور تتولد بـ`src/gen_looks.py` بالمكتبة (ألوان من بنطرون السكن بـkmeans + نقشة مولدة؛ الخشب يتحدد باللون). سكن جديد لقوة = أضفه لـLOOKS وشغّل السكربت. إذا المستخدم سوّى صورة بجمني لقوة معينة، حطها بنفس الاسم.
- من 0.21.0: `Char.MG_OF / SNIPER_OF / AT_OF` (الافتراضي rpk / svd / rpg7؛ داعش 20% m16). فرقة `sniper` آخر عنصر بـD.SQUADS (index 6، لا تغيّر ترتيب الباقي لأن ai.gd يستخدم 3/4/5)، ينبطح لما `still_t>1`. AT4 مبني بـ`src/at4.py` بنفس نقاط rpg7 (بدون رأس صاروخ). موديلات جديدة: `src/norm.py <id>` (يوجّه ويحجّم ويخبز) + `src/side.py` (صورة جانبية بشبكة 5سم لقراءة النقاط) + `src/reimg.py` (يبدّل صورة glb). PKM لسه ماله موديل (ماكو بـOpenGameArt). من 0.21.2 سكنات جمني الأصلية بـ`src/gemini/` (ترقيع الفراغات + تصغير 1024 + `reimg.py` + `gen_looks.py`).
- من 0.22.0: MP5 / VHS-2 / Benelli M4 (`benelli`) مبنية بـ`src/profile_guns.py` (أشكال جانبية بالسنتيمتر مبثوقة، UV إسقاط جانبي) وسكناتها صور جمني مطابقة بـ`src/tex.py`. G36 مبني من صورة جمني نفسها (`src/g36mesh.py`: حدود الصورة → منحني مبثوق). الصور الأصلية بـ`src/gemini/`. `Char.RIFLE_MIX` بندقية ثانية لنسبة من القوة، `SHOTGUN_OF` للاقتحام. ماكو looks لهالأربعة (أسود للكل). المتروكة: Barrett وAUG وG3 وPKM.
- `tools_local/lineup.gd` (مو بالمستودع): صف 5 جنود بأسلحتهم `-s tools_local/lineup.gd -- --kind=rifle|mg|rpg|sniper --from=0|5 --out=x.png`.
- `shots.gd --member=N` يتبع جندي معين بالفرقة (الأدوار rifle, mg, rpg, assault)، و`--dist=` بعد الكاميرا.
- فحص المسكة: `tools_local/poses.gd` (مو بالمستودع؛ يرسم كل حركة بجندي، `--stick` للعصا، `--side=1` للعدو، `--kind=rpg`).

## الفحص
- صور المعركة: `xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 -- --test --shots --n=30 --every=0.3 --wait=0.5 --pick=0 [--pin=N --throw=N --flash --side=1] --out=/tmp/x` (scripts/shots.gd). لازم `--fixed-fps` وإلا الجسم يبين متأخر عن دائرته.
- أصوات الجندي: `private/packs/snd2/<نوع>_<رقم>.ogg` من `_packs/sounds/ironstorm_cut` بالمكتبة.
- Godot بـ`/home/claude/tools` (نزّله من GitHub releases إذا مو موجود). معارك آلية: `-- --demo`.
- صور: `xvfb-run` + `--write-movie` أو حفظ الشاشة من سكربت.
