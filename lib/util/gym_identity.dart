import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A gym's own colour and letter, so a list of gyms is scannable.
///
/// The seed has no photographs, and giving every card the same GymReach mark
/// made three different gyms look like one broken card. Each gym now gets a
/// tone from a fixed brand family, chosen by its id, and its first letter on
/// it. It is not a photo and it does not pretend to be one.
Color gymTone(AppTokens t, String gymId) {
  // Navy, emerald and the two steps between them: the identity's own family,
  // dark enough that a white letter clears it at any size.
  const List<Color> tones = <Color>[
    Color(0xFF101C2C),
    Color(0xFF0F6B50),
    Color(0xFF1D3A4E),
    Color(0xFF175E4C),
    Color(0xFF2A3B52),
    Color(0xFF0B4E42),
  ];
  final int index = gymId.hashCode.abs() % tones.length;
  return tones[index];
}

/// The letter a gym's tile carries: the first letter of its name.
String gymInitial(String name) {
  final String trimmed = name.trim();
  if (trimmed.isEmpty) {
    return 'ج';
  }
  return String.fromCharCode(trimmed.runes.first);
}
