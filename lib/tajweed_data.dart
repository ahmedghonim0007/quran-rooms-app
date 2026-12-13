/// The tajweed section: four courses, the last one opening when the first is
/// finished.
///
/// Every episode below was read from its own playlist: the id, the title and
/// the length are YouTube's, not typed in by hand.
class TajweedLesson {
  const TajweedLesson({required this.title, required this.youtubeId, required this.length});

  final String title;

  /// The YouTube id of the episode: the app plays it inside its own player.
  final String youtubeId;

  /// How long it runs, as YouTube shows it.
  final String length;
}

class TajweedCourse {
  const TajweedCourse({
    required this.id,
    required this.title,
    required this.sheikh,
    required this.note,
    required this.playlistId,
    required this.total,
    required this.avatar,
    required this.lessons,
    this.locked = false,
  });

  final String id;
  final String title;
  final String sheikh;
  final String note;
  final String playlistId;

  /// The whole course, added up.
  final String total;

  /// The sheikh's own picture, as his channel shows it.
  final String avatar;

  /// Whether the course waits for the first one to be finished.
  final bool locked;
  final List<TajweedLesson> lessons;
}

const List<TajweedCourse> kTajweedCourses = <TajweedCourse>[
  TajweedCourse(
    id: 'tajweed',
    title: 'تعليم التجويد',
    sheikh: 'الشيخ علاء حامد',
    note: 'الدورة الأولى: تعلّم التجويد بطريقة عملية مبسطة، ست حلقات من أولها لآخرها.',
    playlistId: 'PL1i_D1Vw3d5PrPubon8D1z9Cl3Hl8jJsX',
    total: '7 ساعة و48 دقيقة',
    avatar: 'assets/tajweed/alaa.jpg',
    lessons: <TajweedLesson>[
      TajweedLesson(title: 'تعلم التجويد بطريقة عملية مبسطة (1)', youtubeId: 'exqxpd33s1Q', length: '1:15:43'),
      TajweedLesson(title: 'تعلم التجويد بطريقة عملية مبسطة (2)', youtubeId: 'mgKuf7JMYQg', length: '1:15:50'),
      TajweedLesson(title: 'تعلم التجويد بطريقة عملية مبسطة (3)', youtubeId: 'P9gOC0jKqpU', length: '1:18:04'),
      TajweedLesson(title: 'تعلم التجويد بطريقة عملية مبسطة (4)', youtubeId: 'VKxwdOPBLt4', length: '1:16:07'),
      TajweedLesson(title: 'تعلم التجويد بطريقة عملية مبسطة (5)', youtubeId: 'hp-GlZQhBEk', length: '1:20:07'),
      TajweedLesson(title: 'تعلم التجويد بطريقة عملية مبسطة (6) — الدرس الأخير', youtubeId: 'Th6uDpvHxrQ', length: '1:22:16'),
    ],
  ),
  TajweedCourse(
    id: 'makharij',
    title: 'مخارج الحروف والصفات',
    sheikh: 'الشيخ ياسر سلامة',
    note: 'مخارج الحروف وصفاتها والتفخيم والترقيق، بالترتيب: المخرج أولاً ثم الصفة.',
    playlistId: 'PLV2pvap3uE6AVYbOt93IR2XK7bVXgc3Y4',
    total: 'ساعة و11 دقيقة',
    avatar: 'assets/tajweed/yasser.jpg',
    lessons: <TajweedLesson>[
      TajweedLesson(title: '(( مخارج الحروف )) ياسر سلامة', youtubeId: 'Sdf4DBwxP9Y', length: '14:49'),
      TajweedLesson(title: '((صفات الحروف)) الصفات التي لها ضد // ياسر سلامة', youtubeId: '1ZQA3DYzhoU', length: '30:42'),
      TajweedLesson(title: '((صفات الحروف )) الصفات التي لا ضد لها // ياسر سلامة', youtubeId: 'A0YNYx9zJTs', length: '18:57'),
      TajweedLesson(title: '((( التفخيم والترقيق في 7 دقائق ))) ياسر سلامة', youtubeId: 'Rxlio-XoABs', length: '6:55'),
    ],
  ),
  TajweedCourse(
    id: 'two_minutes',
    title: 'التجويد في دقيقتين',
    sheikh: 'الشيخ ياسر سلامة',
    note: 'كل حكم في دقيقتين: النون والميم، القلقلة، المدود. مراجعة سريعة بعد الدورة الأولى.',
    playlistId: 'PLV2pvap3uE6CIve876vyPqezOUsSXLCww',
    total: '18 دقيقة',
    avatar: 'assets/tajweed/yasser.jpg',
    lessons: <TajweedLesson>[
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( أحكام النون والميم المشددتين )', youtubeId: 'GMFOhwsH6z0', length: '1:46'),
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( حكم القلقلة )', youtubeId: 'N_j6U9LVz6Y', length: '2:08'),
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( أحكام الميم الساكنة)', youtubeId: 's1iVxMx_sPo', length: '2:11'),
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( أحكام النون الساكنة والتنوين 01)', youtubeId: 'zCY3n64fxN4', length: '2:14'),
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( أحكام النون الساكنة والتنوين 02)', youtubeId: 'sTMXoR_SUNA', length: '2:26'),
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( أحكام المد01) المد بسبب الهمز', youtubeId: 'mf9P3PYWfnc', length: '2:59'),
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( أحكام المد02) المد بسبب السكون', youtubeId: 'pYvWqsmZsMg', length: '1:58'),
      TajweedLesson(title: 'تعلم التجويد في دقيقتين ( أحكام المد03) المد بسبب السكون (اللازم الحرفي )', youtubeId: '0BBdLpJLDFA', length: '2:33'),
    ],
  ),
  TajweedCourse(
    id: 'reading',
    title: 'تعليم القراءة الصحيحة',
    sheikh: 'الشيخ ياسر سلامة',
    note: 'الدورة الأخيرة: طريق حفظ القرآن الكريم — القراءة الصحيحة، من الفاتحة إلى المجادلة.',
    playlistId: 'PLV2pvap3uE6AzF3j8h1T4YZgJ-saCKji0',
    total: '16 ساعة و1 دقيقة',
    avatar: 'assets/tajweed/yasser.jpg',
    locked: true,
    lessons: <TajweedLesson>[
      TajweedLesson(title: 'تعلم قراءة الفاتحة قراءة صحيحة', youtubeId: '3Evk4P6id_s', length: '10:33'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الإخلاص) ياسر سلامة', youtubeId: 'ilJBOUI7LTY', length: '5:53'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الفلق) ياسر سلامة', youtubeId: '0q-oGAK7mCw', length: '6:20'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الناس) ياسر سلامة', youtubeId: 'q1fnVGUfCWY', length: '3:59'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة النصر) ياسر سلامة', youtubeId: 'v_MfBikmstE', length: '5:56'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة المسد) ياسر سلامة', youtubeId: 'QIyWVYfmGx0', length: '6:35'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الكافرون) ياسر سلامة', youtubeId: 'yi0g4UFhrT0', length: '7:55'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة قريش) ياسر سلامة', youtubeId: '2TAYWX9zjvE', length: '7:20'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الماعون) ياسر سلامة', youtubeId: 'Uc-OenVj6VI', length: '6:45'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الكوثر) ياسر سلامة', youtubeId: 'EaJfmKsTkHY', length: '3:29'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة العصر) ياسر سلامة', youtubeId: 'P30ooAHG3ZQ', length: '5:15'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الهمزة) ياسر سلامة', youtubeId: 'EuixWOERYyo', length: '8:09'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الفيل) ياسر سلامة', youtubeId: 'r4ucMqwmjNU', length: '6:35'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة القارعة) ياسر سلامة', youtubeId: 'PVOLpON8NLw', length: '8:11'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة التكاثر) ياسر سلامة', youtubeId: 'm22K-Qigb5M', length: '6:09'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الزلزلة) ياسر سلامة', youtubeId: 'JdO86Bjz04s', length: '10:00'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة العاديات) ياسر سلامة', youtubeId: '2yuDYyoKvLo', length: '10:03'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة البينة) ياسر سلامة', youtubeId: '4wRNoCdtWIg', length: '15:56'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة القدر) ياسر سلامة', youtubeId: 'cTxEIE_eVkg', length: '6:58'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة العلق) ياسر سلامة', youtubeId: 'kGDa8Kx2UzU', length: '16:18'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة التين) ياسر سلامة', youtubeId: 'xyrU6qbPvEU', length: '7:12'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الشرح) ياسر سلامة', youtubeId: 'xLHxQVDMbw8', length: '8:34'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الضحى) ياسر سلامة', youtubeId: 'J5k2qim8nzo', length: '8:27'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الليل) ياسر سلامة', youtubeId: 'WoPmjrrtckY', length: '15:14'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الشمس) ياسر سلامة', youtubeId: 'om2Ucou6oV0', length: '11:55'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة البلد) ياسر سلامة', youtubeId: 'T42DCFHphc4', length: '16:16'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الفجر) ياسر سلامة', youtubeId: 'pmZMu8rcHGI', length: '28:45'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الغاشية) ياسر سلامة', youtubeId: 'Ocbk-05vpLg', length: '19:47'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة الأعلى ) ياسر سلامة', youtubeId: 'K2rsSVKDwfE', length: '16:57'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة الطارق ) ياسر سلامة', youtubeId: '60Q7jdtfm0s', length: '14:42'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة البروج ) ياسر سلامة', youtubeId: 'P92HoRSX16M', length: '16:21'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة الانشقاق ) ياسر سلامة', youtubeId: 'zYBbkprFh9U', length: '16:43'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة المطففين ) ياسر سلامة', youtubeId: 'uy4__fb9kE4', length: '25:17'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة الانفطار ) ياسر سلامة', youtubeId: 'TGsRYKWJLfo', length: '14:00'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة التكوير ) ياسر سلامة', youtubeId: '2aovNRBpL9s', length: '17:05'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة عبس ) ياسر سلامة', youtubeId: 'BwJw-FSOalw', length: '27:39'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة النازعات ) ياسر سلامة', youtubeId: '1dvic-47Y8k', length: '32:52'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة ( سورة النبأ ) ياسر سلامة', youtubeId: 'gjUPQrgvBmY', length: '24:15'),
      TajweedLesson(title: 'تعلم معنا القراءة الصحيحة (سورة الملك) ياسر سلامة', youtubeId: '2mS0yqmoOrM', length: '1:06:41'),
      TajweedLesson(title: 'تعلم معنا قراءة القرآن قراءة صحيحة (( سورة المعارج )) ياسر سلامة', youtubeId: 'tnGIwh6p334', length: '46:09'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة /سورة نوح //ياسر سلامة', youtubeId: 'tBmsJjHSy6o', length: '45:59'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة الجن)) ياسرسلامة', youtubeId: '0p_DXsT7MLw', length: '49:08'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة المزمل)) ياسرسلامة', youtubeId: 'fuyNB2xb6ZY', length: '38:42'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة القيامة)) ياسرسلامة', youtubeId: 'Q-WwXTkTZRo', length: '36:10'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة المدثر)) ياسرسلامة', youtubeId: 'UIhy9O-8f7c', length: '51:06'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة الإنسان)) ياسرسلامة', youtubeId: 'Gm6JencCYps', length: '47:47'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة المرسلات)) ياسرسلامة', youtubeId: 'g_A7sr1rU7U', length: '37:31'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة المجادلة)) ياسرسلامة', youtubeId: 'WA2BjdLB-Dk', length: '35:24'),
      TajweedLesson(title: 'تعلم قراءة القرآن قراءة صحيحة((سورة المجادلة ٢)) ياسرسلامة', youtubeId: 'u-1uwFMHeO4', length: '26:37'),
    ],
  ),];
