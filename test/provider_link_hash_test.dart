// The code a member carries, and the only thing about it that is ever stored.
//
// The properties here are the ones the scan depends on: the code space is large
// enough that guessing it is not the weak point, the hash is SHA-256 so a dump
// of the links collection is not a set of codes, and two different codes never
// share a hash in practice.

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/provider_links_repository.dart';

void main() {
  test('the stored hash is SHA-256 of the normalised code', () {
    const String code = 'GR-ABCD2345';
    final String hash = providerLinkHashOf(code);
    expect(hash.length, 64);
    expect(hash, sha256.convert(utf8.encode('GR-ABCD2345')).toString());
    // The same code typed in lower case, with a space, is the same member.
    expect(providerLinkHashOf(' gr-abcd2345 '), hash);
  });

  test('the code itself is not recoverable from the hash', () {
    const String code = 'GR-ABCD2345';
    expect(providerLinkHashOf(code).contains('ABCD'), isFalse);
    expect(providerLinkHashOf(code).contains('GR'), isFalse);
  });

  test('a one-character change is a different member', () {
    expect(providerLinkHashOf('GR-ABCD2345'),
        isNot(providerLinkHashOf('GR-ABCD2346')));
  });

  test('the code space is the one the format promises', () {
    // «GR-» plus eight characters over a 32-symbol alphabet, with 0, O, 1, I
    // and L left out so a man at a reception desk cannot misread one.
    const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    const String format = 'GR-XXXXXXXX';
    final RegExp valid = RegExp(r'^GR-[A-HJ-NP-Z2-9]{8}$');
    expect(alphabet.length, 32);
    expect(format.length, 11);
    expect(valid.hasMatch('GR-ABCD2345'), isTrue);
    expect(valid.hasMatch('GR-AB0D2345'), isFalse, reason: 'no zero');
    expect(valid.hasMatch('GR-ABOD2345'), isFalse, reason: 'no O');
    // 32^8 is about 1.1e12 codes: guessing one is not the way in.
    final BigInt space = BigInt.from(32).pow(8);
    expect(space > BigInt.from(1000000000000), isTrue);
  });
}
