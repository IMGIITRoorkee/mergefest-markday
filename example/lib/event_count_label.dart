// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// What a screen reader says for a day's events, such as "2 events", in each
/// language the example app supports.
String Function(int count) eventCountLabelOf(BuildContext context) {
  final language = Localizations.localeOf(context).languageCode;
  final localizations = MaterialLocalizations.of(context);

  return (count) {
    // Uses the same digits as the date read before it.
    final number = localizations.formatDecimal(count);
    return switch (language) {
      'ar' => Intl.pluralLogic(
          count,
          locale: language,
          one: 'حدث واحد',
          two: 'حدثان',
          few: '$number أحداث',
          many: '$number حدثًا',
          other: '$number حدث',
        ),
      'fa' => '$number رویداد',
      'hi' => '$number कार्यक्रम',
      'he' => Intl.pluralLogic(
          count,
          locale: language,
          one: 'אירוע אחד',
          two: 'שני אירועים',
          other: '$number אירועים',
        ),
      'ur' => Intl.pluralLogic(
          count,
          locale: language,
          one: '$number تقریب',
          other: '$number تقریبات',
        ),
      _ => Intl.pluralLogic(
          count,
          locale: language,
          one: '$number event',
          other: '$number events',
        ),
    };
  };
}
