import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Screen-size helpers for the website. Phones (and narrow browser windows)
/// keep the mobile layout; wide screens get the desktop layout.
class Breakpoints {
  Breakpoints._();

  /// Sidebar instead of the bottom bar.
  static const double wide = 900;

  /// Side-by-side sign-in / form layout.
  static const double split = 760;

  /// Widest a pushed page (booking form, report viewer…) grows.
  static const double page = 880;

  /// Widest the content next to the sidebar grows.
  static const double content = 1040;
}

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= Breakpoints.wide;

/// Centres [child] at most [maxWidth] wide on a cream background, and tells
/// the widgets inside the real width they have.
class WideFrame extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const WideFrame({super.key, required this.child, this.maxWidth = Breakpoints.page});

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    if (mq.size.width < Breakpoints.wide) return child;
    return ColoredBox(
      color: AppColors.surface,
      child: Center(
        child: Container(
          width: maxWidth,
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border.symmetric(vertical: BorderSide(color: AppColors.line)),
          ),
          child: MediaQuery(
            data: mq.copyWith(size: Size(maxWidth, mq.size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// MaterialPageRoute that centres the page on wide screens (see [WideFrame]).
/// Phones look exactly as before.
class AppRoute<T> extends MaterialPageRoute<T> {
  AppRoute({required WidgetBuilder builder, super.settings, super.fullscreenDialog})
      : super(builder: (BuildContext c) => WideFrame(child: builder(c)));
}
