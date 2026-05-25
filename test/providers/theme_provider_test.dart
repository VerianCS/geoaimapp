import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geoaim/src/providers/theme_provider.dart';

void main() {
  group('AppTheme', () {
    test('lightTheme uses Material 3', () {
      expect(AppTheme.lightTheme.useMaterial3, isTrue);
    });

    test('darkTheme uses Material 3', () {
      expect(AppTheme.darkTheme.useMaterial3, isTrue);
    });

    test('lightTheme has light brightness', () {
      expect(AppTheme.lightTheme.brightness, Brightness.light);
    });

    test('darkTheme has dark brightness', () {
      expect(AppTheme.darkTheme.brightness, Brightness.dark);
    });

    test('both themes have centered appbar title', () {
      expect(AppTheme.lightTheme.appBarTheme.centerTitle, isTrue);
      expect(AppTheme.darkTheme.appBarTheme.centerTitle, isTrue);
    });

    test('both themes have zero appbar elevation', () {
      expect(AppTheme.lightTheme.appBarTheme.elevation, 0);
      expect(AppTheme.darkTheme.appBarTheme.elevation, 0);
    });

    test('both themes have zero drawer elevation', () {
      expect(AppTheme.lightTheme.drawerTheme.elevation, 0);
      expect(AppTheme.darkTheme.drawerTheme.elevation, 0);
    });
  });
}
