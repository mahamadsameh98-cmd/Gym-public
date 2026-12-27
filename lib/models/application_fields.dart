// What each kind of provider is asked when he applies.
//
// One list per kind, used by the form that asks the questions and by the
// admin's queue that reads the answers, so the two can never drift apart: a
// field the admin sees is a field the applicant was asked.

import 'admin_dashboard.dart';

class ApplicationField {
  const ApplicationField({
    required this.key,
    required this.label,
    this.hint = '',
    this.number = false,
    this.required = false,
    this.lines = 1,
  });

  final String key;
  final String label;
  final String hint;
  final bool number;
  final bool required;
  final int lines;
}

class ApplicationFields {
  /// The name the applicant's business or practice goes by. It is not the
  /// account's name: a trainer applies with his own, a company with its brand.
  static String nameLabel(ProviderKind kind) => switch (kind) {
        ProviderKind.gym => 'اسم الجيم',
        ProviderKind.coach => 'اسمك زي ما هو في الشهادة',
        ProviderKind.nutritionist => 'اسمك زي ما هو في الشهادة',
        ProviderKind.supplements => 'اسم الشركة أو البراند',
      };

  static String areaLabel(ProviderKind kind) => switch (kind) {
        ProviderKind.gym => 'المنطقة',
        ProviderKind.coach => 'المنطقة اللي بتدرّب فيها',
        ProviderKind.nutritionist => 'المنطقة اللي بتشتغل فيها',
        ProviderKind.supplements => 'المحافظة اللي بتوزّع فيها',
      };

  static List<ApplicationField> forKind(ProviderKind kind) => switch (kind) {
        ProviderKind.gym => const <ApplicationField>[
            ApplicationField(
                key: 'branches',
                label: 'عدد الفروع',
                hint: '1',
                number: true,
                required: true),
            ApplicationField(
                key: 'plan',
                label: 'سعر الاشتراك الشهري',
                hint: '800',
                number: true),
          ],
        ProviderKind.coach => const <ApplicationField>[
            ApplicationField(
                key: 'specialty',
                label: 'بتدرّب على إيه',
                hint: 'حديد وتنشيف',
                required: true),
            ApplicationField(
                key: 'years', label: 'سنين الخبرة', hint: '5', number: true),
            ApplicationField(
                key: 'price',
                label: 'سعر الحصة',
                hint: '250',
                number: true,
                required: true),
            ApplicationField(
                key: 'certificates',
                label: 'الشهادات',
                hint: 'شهادة معتمدة، رقمها',
                lines: 2),
          ],
        ProviderKind.nutritionist => const <ApplicationField>[
            ApplicationField(
                key: 'degree',
                label: 'المؤهل',
                hint: 'بكالوريوس تغذية',
                required: true),
            ApplicationField(
                key: 'years', label: 'سنين الخبرة', hint: '5', number: true),
            ApplicationField(
                key: 'price',
                label: 'سعر الحصة',
                hint: '250',
                number: true,
                required: true),
            ApplicationField(
                key: 'license',
                label: 'رقم الترخيص أو النقابة',
                hint: '',
                lines: 1),
          ],
        ProviderKind.supplements => const <ApplicationField>[
            ApplicationField(
                key: 'products',
                label: 'بتورّد إيه',
                hint: 'بروتين، كرياتين، فيتامينات',
                required: true,
                lines: 2),
            ApplicationField(
                key: 'registration',
                label: 'السجل التجاري',
                hint: 'رقم السجل',
                required: true),
            ApplicationField(
                key: 'delivery',
                label: 'التوصيل',
                hint: 'بنوصّل للجيمات في القاهرة',
                lines: 2),
          ],
      };

  /// Every kind, in the order the picker shows them.
  static const List<ProviderKind> order = <ProviderKind>[
    ProviderKind.coach,
    ProviderKind.nutritionist,
    ProviderKind.gym,
    ProviderKind.supplements,
  ];
}
