# عاصفة الحديد (IronStorm) — ملاحظات لـClaude

## اللعبة
استراتيجية ثلاثية الأبعاد بكاميرا مائلة (مزيج Company of Heroes 3 وMen of War: Assault Squad 2)، Godot 4.4.1، أندرويد (Poco X7 Pro) + ويندوز.
الأطوار: معركة سريعة (3 صعوبات)، قصة (معركة بيجي: الفرقة الذهبية ضد داعش)، الصمود (لسه).

## طريقة الشغل (من 0.13.1)
- الأسلحة: نضبط كل الأسلحة على جندي واحد (شكل من كل الجهات + سُمك + مسكة) قبل ما نوزعها على القوات. لازم تبين حقيقية حتى من قريب (منظور أول/ثالث بالمستقبل). نبّه المستخدم إذا الطريقة تضيّع شغل.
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
- داعش: جسم Swat (`Char.INS_SWAT`) + سكنات المستخدم `skins/isis2.png` (أطلس Swat_0) و`isis2_face.png` (أطلس Swat_1، يتقرا بـ`_tinted`). أجسام Leonard وTripo والعدة (gear) القديمة انشالت من الكود (0.22.1) وملفاتها بأرشيف المكتبة `_archive/ironstorm/`.
- القرار: لا علم ولا شعار لداعش باللعبة.
- تعديلات شكل داعش كلها وقت التحميل بـGodot: `_hidden()` يخفي سطح الخوذة/النظارة، `_puff_head` ينفخ قماش اللثام، `_turban` حلقتين على عظمة Head، `_afghan` يشيل حافظة الفخذ ويسطّح واقي الركبة ويوسع البنطرون.
- من 0.19.0: AK و RPK من Ak trio pack (CC-BY 3.0، الشكر بـREADME وCHANGELOG) بسكنات المستخدم (جمني)، والـM4 من 0.21.3 موديل nisu (CC0) مخفف 50% بمادة وحدة (`src/slim.py`). الرشاش = `rpk` (`kind == "mg"`). البناء والمصادر بـ`_packs/weapons/ironstorm/src/` بالمكتبة. سكن جديد من جمني: يطلع 2048 ومزحوح شوية — `fix.py` بنفس المجلد يرقّع الفراغات وينزله 1024.
- `Char.RIFLE_OF` بندقية كل قوة و`RIFLE_MIX` بندقية ثانية لنسبة منها. ألوان الأسلحة لكل قوة (looks) انلغت بـ0.22.1 بطلب المستخدم — لا ترجعها.
- من 0.21.0: `Char.MG_OF / SNIPER_OF / AT_OF` (الافتراضي rpk / svd / rpg7؛ داعش 20% m16). فرقة `sniper` آخر عنصر بـD.SQUADS (index 6، لا تغيّر ترتيب الباقي لأن ai.gd يستخدم 3/4/5)، ينبطح لما `still_t>1`. AT4 مبني بـ`src/at4.py` بنفس نقاط rpg7 (بدون رأس صاروخ). موديلات جديدة: `src/norm.py <id>` (يوجّه ويحجّم ويخبز) + `src/side.py` (صورة جانبية بشبكة 5سم لقراءة النقاط) + `src/reimg.py` (يبدّل صورة glb). PKM لسه ماله موديل (ماكو بـOpenGameArt). من 0.21.2 سكنات جمني الأصلية بـ`src/gemini/` (ترقيع الفراغات + تصغير 1024 + `reimg.py` + `gen_looks.py`).
- من 0.22.0: MP5 / VHS-2 / Benelli M4 (`benelli`) مبنية بـ`src/profile_guns.py` (أشكال جانبية بالسنتيمتر مبثوقة، UV إسقاط جانبي) وسكناتها صور جمني مطابقة بـ`src/tex.py`. G36 مبني من صورة جمني نفسها (`src/g36mesh.py`: حدود الصورة → منحني مبثوق). الصور الأصلية بـ`src/gemini/`. `Char.RIFLE_MIX` بندقية ثانية لنسبة من القوة، `SHOTGUN_OF` للاقتحام. المتروكة: Barrett وAUG وG3 وPKM.
- TRELLIS (من 0.23.0): ربط Hugging Face بـClaude يمنع تشغيل الـSpaces (gradio=none)، فالتوليد بـGitHub Actions بالمكتبة: workflow `trellis` (`gh api -X POST repos/DrAhmed19/mixamo-library/actions/workflows/trellis.yml/dispatches -f ref=main -f inputs[names]=a,b`) بأسرار HF_TOKEN_1/HF_TOKEN_2 (يتحول للثاني إذا خلصت الدقائق). المدخل `src/gemini/trellis/<id>_pre.png` (خلفية شفافة، تسويها `prep.py` من صورة بيضاء)، والناتج `out/<id>.glb`. بعدها: `src/trellis_norm.py` (اتجاه + حجم من الموديل القديم)، `trellis_flip.py` إذا انقلب، `trellis_mat.py` (لازم: metallic=1 من TRELLIS يبين أسود؛ ويسوي تنعيم حافات 0.5 راديان ويشيل الأحمر/البرتقالي من الصورة — المستخدم ما يريد أحمر). نمط عدة صور: `<id>_mv1..3.png` بالمجلد والاسم `id@seed` (الـBenelli منها). صورة جنب بدل المائلة إذا السلاح نحيف وطويل (الـBenelli المائلة طلعت سلاحين متقاطعين). فحص على جندي: `tools_local/closeup.gd` (مو بالمستودع).
- مسكة الأصابع (0.24.0) بـgunrig.gd: `_curl` يفرد أصابع الحركة ويلفها بـ`CURL_R/CURL_L` (درجات لكل مفصل: إبهام، سبابة، وسطى، بنصر، خنصر)، واتجاه الكف يتعلمه مرة وحدة من لفة وسطى ميكسامو (`palm_local`). `_orient_left` (0.24.2، حسب صور المستخدم المرجعية: الكف لفوگ تحت الواقية، الأصابع تلف من اليمين، الإبهام يسار): الدورة الكبيرة حول محور الساعد (نص بعظمة الساعد ونص بالرسغ) وبعدها تصحيح صغير — لا تدوّر الرسغ وحده (ينعوج، غلطة 0.24.0) ولا تفرض اتجاه الأصابع. `palm_n` (0.25,0.97,0)؛ القاذفات `_palm_dir()` = (1,0,0) للمقبض العمودي. الهدف `fore + (palm_side,palm_up,-palm_fwd)` ناقص `palm_n*palm_gap` (fore = أسفل الواقية). 0.24.3: `_curl` يحسب سلسلة الأصابع بنفسه بالـlocal (set_bone_global_pose للأب ما يوصل للأولاد بنفس الحساب، فالمفاصل كانت تلغي بعض) ومحور مفصلة ثابت `f×n`. `palm_across` (0.6,0,-0.8) يدوّر الكف على طول الواقية (الكف ~10سم أعرض من الواقية). الإبهام لفة سالبة (-25) حتى يمشي على الجنب. أرقام حقيقية: `GRIPDBG=1` يطبع مواقع الأصابع بإحداثيات السلاح (الواقية M4: x ±0.03، y 0.052..0.112). فحص كل الأسلحة: `tools_local/grip.gd --w=id [--off]` (6 حركات × 3 زوايا + زوم اليمنى). بس للقريبين (`FINGER_DIST` 22م). فحص: `tools_local/hands.gd [--off] [--w=id]`.
- الأخمص (0.24.4): `butt` بـpoints.json لكل سلاح (أبعد نقطة لورا، `src/butt.py` بالمكتبة) → meta على عقدة السلاح. بالتصويب (mode 0، بدون lift) `gunrig` يزحزح السلاح حتى `t*butt` = جيب الكتف (`RightArm` + لداخل `pocket_in` + لگدام `pocket_fwd` 0.09 + لجوه `pocket_down`) واليمنى IK. `PALM_ADJ` تعديل كف لكل سلاح، `palm_fwd` -0.035 (لورا = نص الواقية). فحص بنقاط ملونة: `tools_local/grip.gd` (أزرق = الجيب، برتقالي = الأخمص؛ `SEATOFF=1` يطفي التزحزح).
- حجم الإيد (0.24.5): `_shrink_hands` بأول كل فريم: `HAND_S` 0.86 للكفين و`FINGER_S` 0.9 لأول مفصل بالأصابع (المستخدم: الإيد كبيرة والأصابع طويلة).
- الشغل الجاي: جدول الملحقات (نواظير، كشافات، ليزر، مقابض، كواتم) ونقاط تركيبها لكل سلاح.
- `tools_local/lineup.gd` (مو بالمستودع): صف 5 جنود بأسلحتهم `-s tools_local/lineup.gd -- --kind=rifle|mg|rpg|sniper --from=0|5 --out=x.png`.
- `shots.gd --member=N` يتبع جندي معين بالفرقة (الأدوار rifle, mg, rpg, assault)، و`--dist=` بعد الكاميرا.
- فحص المسكة: `tools_local/poses.gd` (مو بالمستودع؛ يرسم كل حركة بجندي، `--stick` للعصا، `--side=1` للعدو، `--kind=rpg`).

## الفحص
- حجم البناء: `[importer_defaults]` بـproject.godot تخلي كل الصور Lossy (WebP) — الصور المستوردة من ~66MB لـ~10MB. السماء نسخة 1K. أي ملف بـ`private/` ينحزم باللعبة حتى لو ما مستعمل، فلا تسحب بالـworkflow ملفات ما نحتاجها.
- دخول المعركة: `game._cover()` غطاء تحميل لحد `_finish()` (بعد الأرض والجنود)، والمنيو يحط نفس الغطاء قبل `change_scene`.
- صور المعركة: `xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 30 -- --test --shots --n=30 --every=0.3 --wait=0.5 --pick=0 [--pin=N --throw=N --flash --side=1] --out=/tmp/x` (scripts/shots.gd). لازم `--fixed-fps` وإلا الجسم يبين متأخر عن دائرته.
- أصوات الجندي: `private/packs/snd2/<نوع>_<رقم>.ogg` من `_packs/sounds/ironstorm_cut` بالمكتبة.
- Godot بـ`/home/claude/tools` (نزّله من GitHub releases إذا مو موجود). معارك آلية: `-- --demo`.
- صور: `xvfb-run` + `--write-movie` أو حفظ الشاشة من سكربت.
