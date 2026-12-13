class Lang {
  const Lang(this.code, this.ar, this.en);
  final String code, ar, en;
}

/// Every language except Hebrew, which the user asked to leave out.
const List<Lang> kLangs = <Lang>[
  Lang('ar', 'العربية', 'Arabic'),
  Lang('en', 'الإنجليزية', 'English'),
];
