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
          const Text(
            '100% free, offline & open source',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
    gap,
    Wrap(
      alignment: WrapAlignment.center,
      spacing: NomiSpace.sm,
      runSpacing: NomiSpace.xs,
      children: [
        for (final (label, icon, url) in [
          ('GitHub repository', Icons.code, repository),
          ('GitHub profile', Icons.person_outline, githubProfile),
          ('Portfolio', Icons.language_outlined, portfolio),
          ('X (Twitter)', Icons.alternate_email, social),
          ('LinkedIn', Icons.work_outline, linkedIn),
          if (repository.isNotEmpty)
            (
              'Report a bug or request a feature',
              Icons.feedback_outlined,
              '$repository/issues',
            ),
        ])
          if (url.isNotEmpty)
            IconButton(
              tooltip: label,
              onPressed: () => openLink(url),
              icon: Icon(icon),
            ),
        if (repository.isNotEmpty)
          IconButton(
            tooltip: 'Share Nomi',
            onPressed: shareNomi,
            icon: const Icon(Icons.share_outlined),
          ),
      ],
    ),
    gap,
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
