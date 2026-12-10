import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/logic/bloc/theme_bloc/theme_bloc.dart';

import '../ui/harness.dart';

void main() {
  setUp(() => HydratedBloc.storage = MemoryStorage());

  SetThemeState? load(Map<String, dynamic> json) =>
      ThemeBloc().fromJson(json) as SetThemeState?;

  test('the font of the phone is the default and is kept', () {
    final bloc = ThemeBloc();
    final state = bloc.state as SetThemeState;
    expect(state.fontFamily, isNull);
    final json = bloc.toJson(state)!;
    expect(json['font_v'], 2);
    expect(load(json)!.fontFamily, isNull);
  });

  test('Nunito saved by older versions was the default font', () {
    expect(
        load({'theme_state': 0, 'font_family': 'Nunito'})!.fontFamily, isNull);
    expect(load({'theme_state': 0})!.fontFamily, isNull);
    expect(load({'theme_state': 0, 'font_family': 'Lato'})!.fontFamily, 'Lato');
  });

  test('the teal of Openreads becomes the indigo of よみごろ', () {
    expect((ThemeBloc().state as SetThemeState).primaryColor, brandColor);
    expect(load({'theme_state': 0, 'primary_color': 0xff3FA796})!.primaryColor,
        brandColor);
    // a color picked by the user stays
    expect(load({'theme_state': 0, 'primary_color': 0xffE91E63})!.primaryColor,
        const Color(0xffE91E63));
  });

  test('Nunito picked in this version is kept', () {
    expect(
        load({'theme_state': 1, 'font_family': 'Nunito', 'font_v': 2})!
            .fontFamily,
        'Nunito');
  });

  test('Japanese text has no tracking and more leading', () {
    final theme = AppTheme.light(seed: Colors.teal, locale: const Locale('ja'));
    expect(theme.textTheme.bodyMedium!.letterSpacing, 0);
    expect(theme.textTheme.bodyMedium!.height, 1.5);
    expect(theme.textTheme.bodyLarge!.height, 1.6);
    final english =
        AppTheme.light(seed: Colors.teal, locale: const Locale('en'));
    expect(english.textTheme.bodyMedium!.letterSpacing, isNull);
  });

  test('AMOLED is black', () {
    final theme = AppTheme.dark(seed: Colors.teal, amoled: true);
    expect(theme.scaffoldBackgroundColor, Colors.black);
    expect(theme.navigationBarTheme.backgroundColor, Colors.black);
  });
}
