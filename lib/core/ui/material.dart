/// The app's single import of Flutter's Material library.
///
/// Flutter 3.47 deprecated `package:flutter/material.dart` in favor of
/// `package:material_ui/material_ui.dart`. That package is a separate copy
/// of Material -- its own Theme, MaterialApp, Scaffold and Material types --
/// and as of 2026-11 none of our dependencies use it (go_router,
/// flutter_riverpod, google_fonts, flutter_painter_v2, fl_chart, ...). Moving
/// now would run two Material libraries side by side: plugin widgets would
/// read the SDK Theme and miss ours, and could fail to find a Material
/// ancestor.
///
/// So every file imports Material through here, and this is the one
/// suppressed deprecation. Migrate by changing this export to
/// `package:material_ui/material_ui.dart` (and adding it to pubspec.yaml)
/// once those dependencies have moved.
library;

// ignore: deprecated_member_use
export 'package:flutter/material.dart';
