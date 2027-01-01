part of 'main.dart';

const repository = String.fromEnvironment(
  'NOMI_REPOSITORY',
  defaultValue: 'https://github.com/Divesh-Kshirsagar/Nomi',
);
const githubProfile = String.fromEnvironment(
  'NOMI_GITHUB_PROFILE',
  defaultValue: 'https://github.com/Divesh-Kshirsagar/',
);
const portfolio = String.fromEnvironment(
  'NOMI_PORTFOLIO',
  defaultValue: 'https://diveshkshirsagar.com',
);
const social = String.fromEnvironment(
  'NOMI_SOCIAL',
  defaultValue: 'https://x.com/Divesh_SK_1',
);
const linkedIn = String.fromEnvironment(
  'NOMI_LINKEDIN',
  defaultValue: 'https://www.linkedin.com/in/divesh-kshirsagar/',
);
const maker = String.fromEnvironment(
  'NOMI_MAKER',
  defaultValue: 'Divesh Kshirsagar',
);

extension _AboutNomi on _State {
  Future<void> openLink(String address) async {
    try {
      final uri = Uri.parse(address);
      if (uri.scheme == 'https' &&
          await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    notice('Could not open this link.');
  }

  Future<void> shareNomi() async {
    try {
      final box = context.findRenderObject() as RenderBox;
      await SharePlus.instance.share(
        ShareParams(
          text: 'Nomi · Offline personal finance\n$repository/releases',
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      notice('Sharing is unavailable.');
    }
  }

  Future<void> document(String asset) async {
    final text = await rootBundle.loadString(asset);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(NomiSpace.xl),
          child: SelectableText(
            text.replaceFirst('# ', ''),
            style: NomiType.body,
          ),
        ),
      ),
    );
  }

  List<Widget> about() => [
    GlassPanel(
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset('assets/icon.png', height: 80, width: 80),
          ),
          title('Nomi', 28),
          FutureBuilder(
            future: PackageInfo.fromPlatform(),
            builder: (_, info) => Text(
              info.hasData
                  ? 'v${info.data!.version} (${info.data!.buildNumber})'
                  : 'Nomi for mobile',
            ),
          ),
          gap,
          Text(
            'Built by $maker',
            style: NomiType.subtitle,
            textAlign: TextAlign.center,
          ),
          const Text(
            '100% free, offline & open source',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
    gap,
    for (final link in [
      ('GitHub repository', repository),
      ('GitHub profile', githubProfile),
      ('Portfolio', portfolio),
      ('X (Twitter)', social),
      ('LinkedIn', linkedIn),
    ])
      if (link.$2.isNotEmpty)
        line(
          Icons.open_in_new,
          link.$1,
          '',
          () => openLink(link.$2),
          plainIcon: true,
        ),
    if (repository.isNotEmpty) ...[
      line(
        Icons.feedback_outlined,
        'Report a bug or request a feature',
        '',
        () => openLink('$repository/issues'),
        plainIcon: true,
      ),
      line(Icons.share_outlined, 'Share Nomi', '', shareNomi, plainIcon: true),
    ],
    line(
      Icons.shield_outlined,
      'Privacy policy',
      '',
      () => document('PRIVACY.md'),
      plainIcon: true,
    ),
    line(
      Icons.article_outlined,
      'Terms & disclaimer',
      '',
      () => document('TERMS.md'),
      plainIcon: true,
    ),
    line(
      Icons.code,
      'GNU GPL v3 or later',
      '',
      () => document('LICENSE'),
      plainIcon: true,
    ),
    line(
      Icons.library_books_outlined,
      'Open-source licenses',
      '',
      () => showLicensePage(context: context, applicationName: 'Nomi'),
      plainIcon: true,
    ),
  ];
}
