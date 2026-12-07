import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key, required this.onEnter});
  final VoidCallback onEnter;

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _pages = PageController();
  bool _opening = true;
  int _page = 0;

  static const _slides = [
    (
      title: 'Catat tugasmu.',
      body:
          'Simpan judul, mata kuliah, dan tenggat supaya tugas kuliahmu terkumpul di satu tempat.'
    ),
    (
      title: 'Ingat sebelum tenggat.',
      body:
          'Pilih pengingat 15 menit sebelum tenggat. Untuk laporan pukul 09.00, TaskFlow mengingatkanmu pukul 08.45.'
    ),
    (
      title: 'Centang yang selesai.',
      body:
          'Selesai mengerjakan tugas? Centang tugasnya. Pengingatnya berhenti dan tugas tetap tersimpan di daftar Selesai.'
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _slides.length - 1) {
      widget.onEnter();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_page + 1);
    } else {
      _pages.nextPage(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    const logo = 'assets/brand/taskflow-logo.png';
    final type = Theme.of(context).textTheme;
    final last = _page == _slides.length - 1;
    return Scaffold(
      backgroundColor: _opening ? AppTheme.voidPaper : AppTheme.voidPlum,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: AnimatedSwitcher(
              duration:
                  reduce ? Duration.zero : const Duration(milliseconds: 240),
              child: _opening
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(28, 20, 28, 22),
                      child: Column(children: [
                        Expanded(
                            child: Center(
                          child: TweenAnimationBuilder<double>(
                            duration: reduce
                                ? Duration.zero
                                : const Duration(milliseconds: 780),
                            tween: Tween(begin: reduce ? 1.0 : 0.0, end: 1.0),
                            curve: Curves.easeOutCubic,
                            child: Image.asset(logo,
                                width: 284, semanticLabel: 'TaskFlow'),
                            builder: (context, t, child) => Opacity(
                              opacity: t,
                              child: ClipRect(
                                  child: Align(
                                alignment: Alignment.centerLeft,
                                widthFactor: .24 + .76 * t,
                                child: child,
                              )),
                            ),
                          ),
                        )),
                        SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.fallbackSeed,
                                  foregroundColor: AppTheme.voidPaper,
                                  minimumSize: const Size(0, 54)),
                              onPressed: () => setState(() => _opening = false),
                              child: const Text('Get Started'),
                            )),
                      ]),
                    )
                  : Column(children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 6),
                        child: Row(children: [
                          Image.asset(logo,
                              width: 100,
                              height: 36,
                              color: AppTheme.voidMist,
                              semanticLabel: 'TaskFlow'),
                          const Spacer(),
                          TextButton(
                              onPressed: widget.onEnter,
                              style: TextButton.styleFrom(
                                  foregroundColor: AppTheme.voidMist),
                              child: const Text('Lewati')),
                        ]),
                      ),
                      Expanded(
                          child: PageView.builder(
                        controller: _pages,
                        itemCount: _slides.length,
                        onPageChanged: (i) => setState(() => _page = i),
                        itemBuilder: (context, i) => CustomScrollView(
                          slivers: [
                            SliverPadding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 28),
                              sliver: SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Spacer(flex: 2),
                                      Center(child: _SlideArtwork(page: i)),
                                      const SizedBox(height: 32),
                                      Text(_slides[i].title,
                                          style: type.displaySmall?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              height: 1.05,
                                              letterSpacing: -1.6,
                                              color: AppTheme.voidPaper)),
                                      const SizedBox(height: 12),
                                      Text(_slides[i].body,
                                          style: type.bodyLarge?.copyWith(
                                              height: 1.5,
                                              color: AppTheme.voidMist)),
                                      const SizedBox(height: 16),
                                      const Spacer(),
                                    ],
                                  )),
                            )
                          ],
                        ),
                      )),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 10, 28, 20),
                        child: Row(children: [
                          Semantics(
                              label:
                                  'Halaman ${_page + 1} dari ${_slides.length}',
                              child: Row(children: [
                                for (var i = 0; i < _slides.length; i++)
                                  AnimatedContainer(
                                    duration: reduce
                                        ? Duration.zero
                                        : const Duration(milliseconds: 180),
                                    width: i == _page ? 24 : 7,
                                    height: 5,
                                    margin: const EdgeInsets.only(right: 5),
                                    decoration: BoxDecoration(
                                        color: i == _page
                                            ? AppTheme.voidPaper
                                            : AppTheme.voidLavender
                                                .withValues(alpha: .55),
                                        borderRadius: BorderRadius.circular(4)),
                                  ),
                              ])),
                          const Spacer(),
                          if (last)
                            Flexible(
                                flex: 4,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.voidMist,
                                      foregroundColor: AppTheme.voidInk,
                                      minimumSize: const Size(0, 48)),
                                  onPressed: _next,
                                  child: const Text('Buka daftar tugas'),
                                ))
                          else
                            IconButton.filled(
                              tooltip: 'Lanjut',
                              onPressed: _next,
                              style: IconButton.styleFrom(
                                  backgroundColor: AppTheme.voidMist,
                                  foregroundColor: AppTheme.voidInk,
                                  minimumSize: const Size(52, 52)),
                              icon: const Icon(Icons.arrow_forward_rounded),
                            ),
                        ]),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

// The three illustrations follow the same assignment from creation to completion.
class _SlideArtwork extends StatelessWidget {
  const _SlideArtwork({required this.page});
  final int page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
          child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 300,
          height: 210,
          child: switch (page) {
            0 => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Transform.rotate(
                    angle: -.055,
                    child: const _TaskStrip(
                        label: 'Baca materi',
                        icon: Icons.menu_book_outlined,
                        fill: AppTheme.voidLavender)),
                const SizedBox(height: 6),
                const Padding(
                    padding: EdgeInsets.only(left: 22),
                    child: _TaskStrip(
                        label: 'Kumpulkan laporan',
                        icon: Icons.description_outlined,
                        fill: AppTheme.voidPaper)),
                const SizedBox(height: 6),
                Transform.rotate(
                    angle: .04,
                    child: const _TaskStrip(
                        label: 'Latihan presentasi',
                        icon: Icons.slideshow_rounded,
                        fill: AppTheme.voidMist)),
              ]),
            1 => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    DecoratedBox(
                        decoration: BoxDecoration(
                            color: AppTheme.voidMist,
                            borderRadius: BorderRadius.circular(24)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 22, vertical: 14),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(children: [
                                  Icon(Icons.notifications_active_outlined,
                                      size: 20, color: AppTheme.fallbackSeed),
                                  SizedBox(width: 8),
                                  Flexible(
                                      child: Text('Pengingat laporan',
                                          style: TextStyle(
                                              color: AppTheme.voidPlum)))
                                ]),
                                FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text('08.45',
                                        style: theme.displayLarge?.copyWith(
                                            color: AppTheme.voidInk,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -3))),
                              ]),
                        )),
                    const SizedBox(height: 8),
                    const Align(
                        alignment: Alignment.centerRight,
                        child: Text('Tenggat  09.00',
                            style: TextStyle(color: AppTheme.voidMist))),
                  ]),
            _ => const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle_rounded,
                        size: 78, color: AppTheme.voidLavender),
                    SizedBox(height: 14),
                    _TaskStrip(
                        label: 'Kumpulkan laporan',
                        icon: Icons.check_box_rounded,
                        fill: AppTheme.voidMist,
                        done: true),
                  ]),
          },
        ),
      )),
    );
  }
}

class _TaskStrip extends StatelessWidget {
  const _TaskStrip(
      {required this.label,
      required this.icon,
      required this.fill,
      this.done = false});
  final String label;
  final IconData icon;
  final Color fill;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration:
          BoxDecoration(color: fill, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(icon, color: AppTheme.fallbackSeed, size: 22),
        const SizedBox(width: 12),
        Expanded(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label,
                    style: TextStyle(
                        color: AppTheme.voidInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        decoration:
                            done ? TextDecoration.lineThrough : null)))),
      ]),
    );
  }
}
