// ignore: deprecated_member_use
import 'package:flutter/material.dart';

const ink = Color(0xff202124);
const muted = Color(0xff656970);
const sun = Color(0xffffd641);
const butter = Color(0xfffff2bd);
const line = Color(0xffe4e6e9);
const mist = Color(0xfff5f6f8);

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: sun).copyWith(
      primary: ink,
      onPrimary: Colors.white,
      primaryContainer: butter,
      onPrimaryContainer: ink,
      secondary: ink,
      secondaryContainer: butter,
      onSecondaryContainer: ink,
      surface: Colors.white,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerHighest: mist,
      outlineVariant: line,
      surfaceTint: Colors.transparent);
  final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: line));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: ink,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false),
    dividerTheme: const DividerThemeData(thickness: 1, space: 1, color: line),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: Color(0xffeab500)),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: mist,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: Color(0xffd1a107), width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        errorMaxLines: 3),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            backgroundColor: sun,
            foregroundColor: ink,
            minimumSize: const Size(48, 52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 16,
                fontWeight: FontWeight.w700))),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            foregroundColor: ink,
            textStyle: const TextStyle(
                fontFamily: 'Roboto',
                fontWeight: FontWeight.w600,
                fontSize: 14))),
    snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: TextStyle(color: Colors.white)),
    bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)))),
  );
}

Duration motion(BuildContext context, [int ms = 200]) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: ms);

class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xfffff2a4), sun, Color(0xffffbd14)]),
          borderRadius: BorderRadius.circular(size * .27),
          border:
              Border.all(color: const Color(0xffffeb94), width: size * .023),
          boxShadow: [
            BoxShadow(
                color: const Color(0xffdaa014), offset: Offset(0, size * .065)),
            BoxShadow(
                color: const Color(0x45cd8c00),
                blurRadius: size * .23,
                offset: Offset(0, size * .16))
          ]),
      child: Icon(Icons.check_rounded,
          size: size * .81,
          color: const Color(0xff135be4),
          shadows: const [Shadow(color: Colors.white, offset: Offset(0, 1))]));
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => const Row(children: [
        Mark(),
        SizedBox(width: 10),
        Flexible(
            child: Text('Tender Mate',
                style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    letterSpacing: -.6)))
      ]);
}

class Arrival extends StatelessWidget {
  const Arrival({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motion(context, 250),
      curve: Curves.easeOutCubic,
      builder: (context, x, child) => Opacity(
          opacity: x,
          child: Transform.translate(
              offset: Offset(0, 8 * (1 - x)), child: child)),
      child: child);
}

class LoadingCenter extends StatelessWidget {
  const LoadingCenter(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, bounds) {
          final indicator = SizedBox.square(
            dimension: 34,
            child: CircularProgressIndicator(
              semanticsLabel: text,
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
              value: MediaQuery.disableAnimationsOf(context) ? 0.75 : null,
            ),
          );
          return Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              Center(child: indicator),
              if (bounds.maxHeight >= 130)
                Positioned(
                  top: bounds.maxHeight / 2 + 31,
                  left: 12,
                  right: 12,
                  child: ExcludeSemantics(
                    child: Text(text,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, color: muted)),
                  ),
                ),
            ],
          );
        },
      );
}

class Notice extends StatelessWidget {
  const Notice(this.title, this.text, this.label, this.action,
      {super.key, this.icon = Icons.info_outline_rounded});
  final String title, text, label;
  final VoidCallback action;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 34, color: muted),
        const SizedBox(height: 14),
        Text(title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text(text,
            style: const TextStyle(color: muted), textAlign: TextAlign.center),
        const SizedBox(height: 14),
        OutlinedButton(onPressed: action, child: Text(label))
      ]));
}
