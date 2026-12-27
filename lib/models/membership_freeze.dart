import '../util/format.dart';

/// A gym's freeze offer. Null or zero means the gym does not offer freezing, so
/// the member must not see the control at all.
class FreezePolicy {
  const FreezePolicy({this.maxDays});
  final int? maxDays;
  bool get offered => maxDays != null && maxDays! > 0;

  /// The reason a requested length cannot be submitted, or null when it can.
  String? reject(int? days) {
    if (!offered) return 'الجيم مش بيسمح بتجميد العضوية.';
    if (days == null || days < 1) return 'اختار عدد أيام من 1 لـ ${maxDays!}.';
    if (days > maxDays!) return 'أقصى مدة عند الجيم ${maxDays!} يوم.';
    return null;
  }

  /// The control's own words, built from the gym's number, never a fixed 7.
  String get label => offered
      ? 'تجميد العضوية حتى ${countLabel(maxDays!, 'أيام', 'يوم', 'يومين')}'
      : '';
}
