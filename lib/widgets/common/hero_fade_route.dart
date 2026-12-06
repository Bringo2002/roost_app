import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A route for a page reached by a Hero flight, such as the property photo
/// that flies from a listing card into the detail page.
///
/// The app theme slides pages in from the right. That moves the destination
/// while the photo is still flying toward it, so the flight stutters. On
/// Android this route fades the page in over a stationary destination
/// instead, and the system back gesture still works there.
///
/// On iOS it stays the normal platform route: iOS has no system back
/// gesture, so keeping the interactive edge-swipe back matters more than
/// the fade.
///
/// With reduced motion on (Android only) the page appears at once and its
/// Heroes are switched off, so there is neither a fade nor a flight.
Route<T> heroFadeRoute<T>({required WidgetBuilder builder}) {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return MaterialPageRoute<T>(builder: builder);
  }

  bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => HeroMode(
      enabled: !reduceMotion(context),
      child: builder(context),
    ),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduceMotion(context)) return child;
      return FadeTransition(
        opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
        child: child,
      );
    },
    transitionDuration: const Duration(milliseconds: 350),
    reverseTransitionDuration: const Duration(milliseconds: 300),
  );
}
