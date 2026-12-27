import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/entitlements/entitlements.dart';
import '../../widgets/entitlement_gate.dart';
import 'booking_flow_screen.dart';

/// The way into a gym subscription.
///
/// Subscribing is the one thing a free account cannot do: it may find a gym,
/// see where it is and open its page, and the subscription itself needs premium.
/// Every entry point goes through here, so no route reaches the payment screen
/// without the same answer.
class SubscriptionGateScreen extends StatelessWidget {
  const SubscriptionGateScreen({
    super.key,
    required this.api,
    required this.gymId,
    this.planId,
    this.branchId,
  });

  final ApiClient api;
  final String gymId;
  final String? planId;
  final String? branchId;

  @override
  Widget build(BuildContext context) {
    return EntitlementGate(
      api: api,
      feature: Feature.booking,
      enforce: true,
      title: 'الاشتراك في الجيم',
      subtitle: 'الاشتراك محتاج الخطة المدفوعة',
      builder: (BuildContext _) => BookingFlowScreen(
        api: api,
        gymId: gymId,
        planId: planId,
        branchId: branchId,
      ),
    );
  }
}
