/// كتالوج المحاضرات الموثق حياً في 2026-12-30.
///
/// التحقق: كل رابط فتح أو بحث عنه في يومه فظهر حياً
/// بعنوانه وقناته، والحلقتان المطلوبتان بمعرفيهما،
/// وبودكاست أمجد سمير من رابطه الرسمي الذي يسمي موقعه
/// amgadsamir.com، وصوت محمد سيد حاج من بودكاست حقوقه
/// المعلنة «© لكل مسلم ومسلمة». ما لم يوثق مصدره
/// الرسمي لم يدّعَ رسمياً، وما لا تشغيل مباشراً موثقاً
/// له بقي صفحة مصدر تفتح عند صاحبها. لا روابط ميتة
/// ولا روابط مخمّنة: كل معرف هنا جاء من مصدره المنشور.
library;

import 'package:hamish_almushaf/features/lectures/lectures_models.dart';

const String _youtubeRights =
    'يعرض بمشغل يوتيوب الرسمي من قناة ناشره، والحقوق لصاحبها.';
const String _taybaRights =
    'من قناة طيبة الفضائية السودانية على يوتيوب، يعرض بمشغل '
    'يوتيوب الرسمي والحقوق للقناة.';
const String _islamwebRights =
    'من مكتبة إسلام ويب الصوتية للاستماع والتنزيل عندها، '
    'والحقوق لأصحابها.';

/// المشايخ السودانيون أولاً بترتيب حازم، ثم بقية المشايخ.
const List<LectureSheikh> lectureSheikhs = <LectureSheikh>[
  LectureSheikh(
    id: 'mohamed-sayed-haj',
    name: 'محمد سيد حاج',
    sudanese: true,
    tagline: 'رحمه الله، داعية سوداني صاحب محاضرات خالدة',
    sourceLabel: 'الموقع الرسمي mohamedsayed.com',
    sourceUrl: 'https://mohamedsayed.com/',
    lectures: <Lecture>[
      Lecture(
        id: 'sayed-haj-madarij-01',
        title: 'مدارج السالكين: مقدمة',
        kind: LectureKind.audio,
        url: 'https://archive.org/download/Hajj-madarij/01.mp3',
        sourceLabel: 'بودكاست مدارج السالكين',
        rightsNote: 'حقوق البودكاست المعلنة: © لكل مسلم ومسلمة، '
            'فيسمع وينزّل داخل التطبيق.',
        seriesLabel: 'مدارج السالكين بين منازل إياك نعبد وإياك نستعين',
      ),
      Lecture(
        id: 'sayed-haj-madarij-02',
        title: 'مدارج السالكين: مراتب الإيمان',
        kind: LectureKind.audio,
        url: 'https://archive.org/download/Hajj-madarij/02.mp3',
        sourceLabel: 'بودكاست مدارج السالكين',
        rightsNote: 'حقوق البودكاست المعلنة: © لكل مسلم ومسلمة، '
            'فيسمع وينزّل داخل التطبيق.',
        seriesLabel: 'مدارج السالكين بين منازل إياك نعبد وإياك نستعين',
      ),
      Lecture(
        id: 'sayed-haj-official-site',
        title: 'محاضراته وخطبه في موقعه الرسمي',
        kind: LectureKind.sourcePage,
        url: 'https://mohamedsayed.com/',
        sourceLabel: 'الموقع الرسمي',
        rightsNote: 'مكتبة موقعه الرسمي للاستماع والتنزيل عندها.',
      ),
    ],
  ),
  LectureSheikh(
    id: 'mohamed-alamin-ismail',
    name: 'محمد الأمين إسماعيل',
    sudanese: true,
    tagline: 'داعية سوداني، خطب ومحاضرات وديوان إفتاء',
    sourceLabel: 'قناته الرسمية على يوتيوب',
    sourceUrl: 'https://www.youtube.com/@drmohalamin',
    lectures: <Lecture>[
      Lecture(
        id: 'alamin-wasaya',
        title: 'خطبة الجمعة: وصايا جامعة نافعة',
        kind: LectureKind.video,
        youtubeId: 'YYHOXtksw8g',
        sourceLabel: 'القناة الرسمية للشيخ',
        rightsNote: _youtubeRights,
      ),
      Lecture(
        id: 'alamin-ittiba-alhawa',
        title: 'اتباع الهوى',
        kind: LectureKind.sourcePage,
        url: 'https://audio.islamweb.net/audio/info/421326/'
            '%D8%A7%D8%AA%D8%A8%D8%A7%D8%B9-%D8%A7%D9%84%D9%87%D9%88%D9%89'
            '?tab=lecture&lg=0',
        sourceLabel: 'صوتيات إسلام ويب',
        rightsNote: _islamwebRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'abdulhay-yusuf',
    name: 'عبد الحي يوسف',
    sudanese: true,
    tagline: 'عالم سوداني، ديوان الإفتاء ودروس مفرغة',
    sourceLabel: 'صفحته في صوتيات إسلام ويب (٦٦٦ مادة)',
    sourceUrl: 'https://audio.islamweb.net/audio/lectures/read/929',
    lectures: <Lecture>[
      Lecture(
        id: 'abdulhay-diwan-769',
        title: 'ديوان الإفتاء [769]',
        kind: LectureKind.sourcePage,
        url: 'https://audio.islamweb.net/audio/info/444176',
        sourceLabel: 'صوتيات إسلام ويب',
        rightsNote: _islamwebRights,
      ),
      Lecture(
        id: 'abdulhay-diwan-558',
        title: 'ديوان الإفتاء [558]',
        kind: LectureKind.sourcePage,
        url: 'https://audio.islamweb.com/audio/info/443763',
        sourceLabel: 'صوتيات إسلام ويب',
        rightsNote: _islamwebRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'qismallah-abdulghafar',
    name: 'قسم الله عبد الغفار',
    sudanese: true,
    tagline: 'عالم سوداني، ديوان الإفتاء على قناة طيبة',
    sourceLabel: 'قناة طيبة الفضائية',
    sourceUrl: 'https://youtube.com/TaybaSD',
    lectures: <Lecture>[
      Lecture(
        id: 'qismallah-diwan',
        title: 'ديوان الإفتاء: هل الاحتجاجات خروج على الحاكم؟',
        kind: LectureKind.video,
        youtubeId: 'PlKAq7vUAnQ',
        sourceLabel: 'قناة طيبة الفضائية',
        rightsNote: _taybaRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'adam-ibrahim-elsheein',
    name: 'آدم إبراهيم الشين',
    sudanese: true,
    tagline: 'داعية سوداني، خطب ودروس صوتية يومية',
    sourceLabel: 'صفحته الرسمية على فيسبوك',
    sourceUrl: 'https://www.facebook.com/Dr.AdamIbrahimELsheein',
    lectures: <Lecture>[
      Lecture(
        id: 'adam-majalis',
        title: 'مجالس الطيبين: جريمة إسقاط هيبة العلماء',
        kind: LectureKind.video,
        youtubeId: '_kYBGqc8zJA',
        sourceLabel: 'قناة طيبة الفضائية',
        rightsNote: _taybaRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'issam-aldin-albashir',
    name: 'عصام الدين البشير',
    sudanese: true,
    tagline: 'عالم سوداني، فكر ودعوة ومحاضرات جامعة',
    sourceLabel: 'صفحته الرسمية على يوتيوب',
    sourceUrl: 'https://www.youtube.com/channel/UCcPOmOzl-Nl2roXwX4CQEUQ',
    lectures: <Lecture>[
      Lecture(
        id: 'issam-hawiyatuna',
        title: 'هويتنا أو الهاوية',
        kind: LectureKind.video,
        youtubeId: 'pGlZzYdfCnI',
        sourceLabel: 'يوتيوب',
        rightsNote: _youtubeRights,
      ),
      Lecture(
        id: 'issam-official-channel',
        title: 'محاضراته في صفحته الرسمية على يوتيوب',
        kind: LectureKind.sourcePage,
        url: 'https://www.youtube.com/channel/UCcPOmOzl-Nl2roXwX4CQEUQ',
        sourceLabel: 'صفحته الرسمية على يوتيوب',
        rightsNote: 'يعرض عند مصدره الرسمي، والحقوق لصاحبها.',
      ),
    ],
  ),
  LectureSheikh(
    id: 'mahran-maher-othman',
    name: 'مهران ماهر عثمان',
    sudanese: true,
    tagline: 'داعية سوداني، خطب ودروس على قناة طيبة',
    sourceLabel: 'قناته على يوتيوب',
    sourceUrl: 'https://www.youtube.com/channel/UCFT1cIAHN-B6K2v1FBe6b6g',
    lectures: <Lecture>[
      Lecture(
        id: 'mahran-shababuna',
        title: 'خطبة الجمعة: أدركوا شبابنا من الارتزاق',
        kind: LectureKind.video,
        youtubeId: 'FcJGPQWYf5M',
        sourceLabel: 'قناة طيبة الفضائية',
        rightsNote: _taybaRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'mustafa-abdulqader',
    name: 'مصطفى عبد القادر',
    sudanese: true,
    tagline: 'محمد مصطفى عبد القادر، دروس وخطب سودانية',
    sourceLabel: 'قناته على تيليجرام',
    sourceUrl: 'https://t.me/mohmed_mostafa_abdalgader',
    lectures: <Lecture>[
      Lecture(
        id: 'mustafa-aqabat',
        title: 'عقبات على الطريق',
        kind: LectureKind.video,
        youtubeId: 'vOT60-FN2KQ',
        sourceLabel: 'يوتيوب، أعلنتها قناته على تيليجرام',
        rightsNote: _youtubeRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'muzammil-faqiri',
    name: 'مزمل فقيري',
    sudanese: true,
    tagline: 'داعية سوداني، محاضرات وخطب في التوحيد',
    sourceLabel: 'قناته على يوتيوب',
    sourceUrl: 'https://www.youtube.com/channel/UCH1kx2NJqOWbUzDNka1QCQA',
    lectures: <Lecture>[
      Lecture(
        id: 'muzammil-lectures-playlist',
        title: 'محاضرات الشيخ مزمل فقيري',
        kind: LectureKind.playlist,
        playlistId: 'PL34BU5p5oHvHeJ69lpTwv_wJPb0rOsrNp',
        sourceLabel: 'قناته على يوتيوب',
        rightsNote: _youtubeRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'amjad-samir',
    name: 'أمجد سمير',
    sudanese: false,
    tagline: 'تدبر القرآن وتزكية، بودكاست رسمي وحلقات مرئية',
    sourceLabel: 'الموقع الرسمي amgadsamir.com',
    sourceUrl: 'https://www.amgadsamir.com',
    lectures: <Lecture>[
      Lecture(
        id: 'amjad-podcast',
        title: 'بودكاست الشيخ أمجد سمير: كل الحلقات صوتاً',
        kind: LectureKind.podcastFeed,
        url: 'https://anchor.fm/s/105b13b94/podcast/rss',
        sourceLabel: 'البودكاست الرسمي المرتبط بموقعه',
        rightsNote: 'حلقات تجلب حية من رابطه الرسمي، تسمع وتنزّل '
            'داخل التطبيق والحقوق لصاحبها.',
      ),
      Lecture(
        id: 'amjad-kafirun',
        title: 'ولِيَ دينِ | تدبر سورة الكافرون',
        kind: LectureKind.video,
        youtubeId: 'Sszx7GLkWcg',
        surahNumber: 109,
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
      ),
      Lecture(
        id: 'amjad-fatiha-playlist',
        title: 'اهدنا | تدبر سورة الفاتحة',
        kind: LectureKind.playlist,
        playlistId: 'PLfXwNzxm6Q0U',
        surahNumber: 1,
        seriesLabel: 'اهدنا | تأملات في سورة الفاتحة',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
      ),
      Lecture(
        id: 'amjad-hujurat-playlist',
        title: 'تأملات في سورة الحجرات',
        kind: LectureKind.playlist,
        playlistId: 'PLIi5nfiD0RbOzy1OGXFlFjjrSr7k_0ToG',
        surahNumber: 49,
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
      ),
      Lecture(
        id: 'amjad-burooj',
        title: 'ما أجهلك! | تأملات في سورة البروج',
        kind: LectureKind.video,
        youtubeId: 'hIok9sT3Zck',
        surahNumber: 85,
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'mohamed-alarefe',
    name: 'العريفي',
    sudanese: false,
    tagline: 'محمد بن عبد الرحمن العريفي، محاضرات وخطب',
    sourceLabel: 'الموقع الرسمي arefe.ws',
    sourceUrl: 'https://www.arefe.ws/index.php?com=content&id=1',
    lectures: <Lecture>[
      Lecture(
        id: 'arefe-saada',
        title: 'أسرار السعادة في الدنيا والآخرة',
        kind: LectureKind.video,
        youtubeId: 'oJx6cZXKiqo',
        sourceLabel: 'يوتيوب، يسمي موقع الشيخ الرسمي',
        rightsNote: _youtubeRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'omar-abdulkafi',
    name: 'عمر عبد الكافي',
    sudanese: false,
    tagline: 'دروس وخطب في التزكية والسيرة والدار الآخرة',
    sourceLabel: 'صوتيات إسلام ويب',
    sourceUrl: 'https://audio.islamweb.net/audio/info/122971',
    lectures: <Lecture>[
      Lecture(
        id: 'omar-tawba',
        title: 'التوبة',
        kind: LectureKind.sourcePage,
        url: 'https://audio.islamweb.net/audio/info/122971',
        sourceLabel: 'صوتيات إسلام ويب',
        rightsNote: _islamwebRights,
      ),
      Lecture(
        id: 'omar-fawaid-01',
        title: 'سلسلة شرح كتاب الفوائد [1]',
        kind: LectureKind.sourcePage,
        url: 'https://audio.islamweb.net/audio/info/200747',
        sourceLabel: 'صوتيات إسلام ويب',
        rightsNote: _islamwebRights,
      ),
    ],
  ),
  LectureSheikh(
    id: 'mohamed-ismail-almukaddem',
    name: 'المقدم',
    sudanese: false,
    tagline: 'محمد إسماعيل المقدم، محاضرات أسبوعية جديدة',
    sourceLabel: 'الموقع الرسمي almukaddem.com',
    sourceUrl: 'https://www.almukaddem.com/',
    lectures: <Lecture>[
      Lecture(
        id: 'mukaddem-aafia-15',
        title: 'يستحب الدعاء بالصبر بعد وقوع البلاء لا قبله (العافية)',
        kind: LectureKind.video,
        youtubeId: 'PPaQC_CMRGs',
        sourceLabel: 'موقعه الرسمي almukaddem.com',
        rightsNote: _youtubeRights,
        seriesLabel: 'العافية',
      ),
      Lecture(
        id: 'mukaddem-aafia-14',
        title: 'لا تعرض نفسك للابتلاء (العافية)',
        kind: LectureKind.video,
        youtubeId: 'O-5uEYqummo',
        sourceLabel: 'موقعه الرسمي almukaddem.com',
        rightsNote: _youtubeRights,
        seriesLabel: 'العافية',
      ),
    ],
  ),
  LectureSheikh(
    id: 'mohamed-elghaleez',
    name: 'محمد الغليظ',
    sudanese: false,
    tagline: 'داعية مصري، سلسلة كلمات وبودكاست إيه المشكلة',
    sourceLabel: 'قناته الرسمية على يوتيوب @Mohelghaleez',
    sourceUrl: 'https://www.youtube.com/@Mohelghaleez',
    lectures: <Lecture>[
      Lecture(
        id: 'ghaleez-kalimat-playlist',
        title: 'سلسلة كَلِمات: شرح حديث ابن عباس',
        kind: LectureKind.playlist,
        playlistId: 'PLgqtKVxUxe2pzPJogmu7pKQATSI4eIBAb',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'كَلِمات',
      ),
      Lecture(
        id: 'ghaleez-kalimat-01',
        title: '(1) كنز التواضع | سلسلة كلمات',
        kind: LectureKind.video,
        youtubeId: 'aDC8gZf9YpE',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'كَلِمات',
      ),
      Lecture(
        id: 'ghaleez-kalimat-33',
        title: '(33) النجاة في الآخرة | سلسلة كلمات',
        kind: LectureKind.video,
        youtubeId: '-GTtHX_x-xc',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'كَلِمات',
      ),
      Lecture(
        id: 'ghaleez-eh-elmoshkla',
        title: 'بودكاست إيه المشكلة؟ مع أمير منير وياسر ممدوح',
        kind: LectureKind.sourcePage,
        url: 'https://www.youtube.com/@eh_el_moshkla',
        sourceLabel: 'قناة البودكاست الرسمية على يوتيوب',
        rightsNote: 'يعرض عند مصدره الرسمي، والحقوق لأصحابها.',
      ),
    ],
  ),
  LectureSheikh(
    id: 'amir-mounir',
    name: 'أمير منير',
    sudanese: false,
    tagline: 'داعية مصري، الساعة سبعة وأبواب الجنة',
    sourceLabel: 'قناته الرسمية على يوتيوب @Amirmounirofficial',
    sourceUrl: 'https://www.youtube.com/@Amirmounirofficial',
    lectures: <Lecture>[
      Lecture(
        id: 'amir-saa-sabaa',
        title: 'لا سحر ولا حسد ولا إنس ولا جن هيضرك بإذن الله',
        kind: LectureKind.video,
        youtubeId: 'nPYeaBmwhRM',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'الساعة سبعة',
      ),
      Lecture(
        id: 'amir-official-channel',
        title: 'سلاسله كاملة في قناته الرسمية: أبواب الجنة والساعة سبعة',
        kind: LectureKind.sourcePage,
        url: 'https://www.youtube.com/@Amirmounirofficial',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: 'يعرض عند مصدره الرسمي، والحقوق لصاحبها.',
      ),
      Lecture(
        id: 'amir-eh-elmoshkla',
        title: 'بودكاست إيه المشكلة؟ مع محمد الغليظ وياسر ممدوح',
        kind: LectureKind.sourcePage,
        url: 'https://www.youtube.com/@eh_el_moshkla',
        sourceLabel: 'قناة البودكاست الرسمية على يوتيوب',
        rightsNote: 'يعرض عند مصدره الرسمي، والحقوق لأصحابها.',
      ),
    ],
  ),
  LectureSheikh(
    id: 'yasser-mamdouh',
    name: 'ياسر ممدوح',
    sudanese: false,
    tagline: 'داعية مصري، فيديو الجمعة وبرنامج جولة',
    sourceLabel: 'قناته الرسمية على يوتيوب @YasserMamdouh',
    sourceUrl: 'https://www.youtube.com/@YasserMamdouh',
    lectures: <Lecture>[
      Lecture(
        id: 'yasser-jawla-playlist',
        title: 'برنامج جولة: كل الحلقات',
        kind: LectureKind.playlist,
        playlistId: 'PLVdjsGOClzyGMZThjdo0jBLw1hMNR21uY',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'جولة',
      ),
      Lecture(
        id: 'yasser-nazariya',
        title: 'نظرية أم أويئ في التربية',
        kind: LectureKind.video,
        youtubeId: '-eelspJkmo0',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'فيديو الجمعة',
      ),
      Lecture(
        id: 'yasser-eh-elmoshkla',
        title: 'بودكاست إيه المشكلة؟ مع أمير منير ومحمد الغليظ',
        kind: LectureKind.sourcePage,
        url: 'https://www.youtube.com/@eh_el_moshkla',
        sourceLabel: 'قناة البودكاست الرسمية على يوتيوب',
        rightsNote: 'يعرض عند مصدره الرسمي، والحقوق لأصحابها.',
      ),
    ],
  ),
  LectureSheikh(
    id: 'alaa-hamed',
    name: 'علاء حامد',
    sudanese: false,
    tagline: 'مهندس وداعية مصري، تدبر القرآن وبناء النفس',
    sourceLabel: 'الموقع الرسمي 3laahamed.com',
    sourceUrl: 'https://3laahamed.com/',
    lectures: <Lecture>[
      Lecture(
        id: 'alaa-najun-playlist',
        title: 'سلسلة الناجون من عصر التفاهة',
        kind: LectureKind.playlist,
        playlistId: 'PL1i_D1Vw3d5PXiDrn2_E2J_ZmJIxZh4Xr',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'الناجون من عصر التفاهة',
      ),
      Lecture(
        id: 'alaa-ummahat-playlist',
        title: 'سلسلة أمهات المؤمنين',
        kind: LectureKind.playlist,
        playlistId: 'PL1i_D1Vw3d5ND66UyzMRvBoHF7VuhzAPB',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'أمهات المؤمنين',
      ),
      Lecture(
        id: 'alaa-kayf-nahya-playlist',
        title: 'سلسلة كيف نحيا بالقرآن؟',
        kind: LectureKind.playlist,
        playlistId: 'PL1i_D1Vw3d5O_oywsqadPBJwhdlVFv50L',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'كيف نحيا بالقرآن؟',
      ),
      Lecture(
        id: 'alaa-duha-sharh',
        title: 'تفسير سورتي الضحى والشرح | دورة تفسير جزء عم',
        kind: LectureKind.video,
        youtubeId: 'o-8PO8C52Mc',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'دورة تفسير جزء عم',
      ),
    ],
  ),
  LectureSheikh(
    id: 'samir-mustafa',
    name: 'سمير مصطفى',
    sudanese: false,
    tagline: 'داعية مصري، السيرة النبوية والتزكية والرقائق',
    sourceLabel: 'قناته الرسمية على يوتيوب @samirmoustafa',
    sourceUrl: 'https://www.youtube.com/@samirmoustafa',
    lectures: <Lecture>[
      Lecture(
        id: 'samir-seerah-playlist',
        title: 'سلسلة السيرة النبوية',
        kind: LectureKind.playlist,
        playlistId: 'PLyAhr1KtYSZxRdmNLckWD7WTiOaYTGhbH',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'السيرة النبوية',
      ),
      Lecture(
        id: 'samir-seerah-02',
        title: 'السيرة النبوية (02- أهمية دراسة السيرة)',
        kind: LectureKind.video,
        youtubeId: 'l1RnCJ6o7bk',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'السيرة النبوية',
      ),
      Lecture(
        id: 'samir-seerah-03',
        title: 'السيرة النبوية (03- أسماء النبي ﷺ)',
        kind: LectureKind.video,
        youtubeId: '_Csvgp3exbU',
        sourceLabel: 'قناته الرسمية على يوتيوب',
        rightsNote: _youtubeRights,
        seriesLabel: 'السيرة النبوية',
      ),
    ],
  ),
];

/// الحلقتان المختارتان بمعرفيهما كما طلبهما حازم، موثقتين
/// حياً بعنوانيهما في 2026-12-30.
const List<Lecture> featuredLectures = <Lecture>[
  Lecture(
    id: 'featured-habib-zaynab',
    title: 'أوفى قصة حب... زينب بنت محمد ﷺ والعاص بن الربيع',
    kind: LectureKind.video,
    youtubeId: 'I_zD5qxhk-I',
    seriesLabel: 'الحبيب... كأنك تراه | د. هشام عصمت',
    sourceLabel: 'قناة د. هشام عصمت على يوتيوب',
    rightsNote: _youtubeRights,
  ),
  Lecture(
    id: 'featured-amjad-kafirun',
    title: 'ولِيَ دينِ | تدبر سورة الكافرون',
    kind: LectureKind.video,
    youtubeId: 'Sszx7GLkWcg',
    surahNumber: 109,
    seriesLabel: 'الشيخ أمجد سمير',
    sourceLabel: 'قناته الرسمية على يوتيوب',
    rightsNote: _youtubeRights,
  ),
];

/// شيخ بمعرفه، أو null.
LectureSheikh? lectureSheikhById(String id) {
  for (final LectureSheikh sheikh in lectureSheikhs) {
    if (sheikh.id == id) {
      return sheikh;
    }
  }
  return null;
}

/// حلقة تدبر أمجد سمير لسورة برقمها إن وثقت، لربط
/// المصحف بالمحاضرات: من سورة في المصحف إلى حلقتها.
Lecture? amjadTafsirForSurah(int surahNumber) {
  final LectureSheikh? amjad = lectureSheikhById('amjad-samir');
  if (amjad == null) {
    return null;
  }
  for (final Lecture lecture in amjad.lectures) {
    if (lecture.surahNumber == surahNumber) {
      return lecture;
    }
  }
  return null;
}

/// كل محاضرات الكتالوج المرتبطة بسورة برقمها.
List<Lecture> lecturesForSurah(int surahNumber) {
  return <Lecture>[
    for (final LectureSheikh sheikh in lectureSheikhs)
      for (final Lecture lecture in sheikh.lectures)
        if (lecture.surahNumber == surahNumber) lecture,
  ];
}
