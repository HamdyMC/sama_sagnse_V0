import 'package:flutter/material.dart';
import '../../core/models/sama_models.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../portal/role_portal_screen.dart';

class OrdersTab extends StatelessWidget {
  const OrdersTab({super.key, required this.store});

  final SamaAppStore store;

  static const _pipeline = [
    OrderStatus.validated,
    OrderStatus.prepared,
    OrderStatus.inTransit,
    OrderStatus.completed,
  ];

  Future<void> _openCancelRequestDialog(
    BuildContext context,
    CustomerOrder order,
  ) async {
    final reasonCtrl = TextEditingController();
    String? errorMsg;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Demande d’annulation — ${order.orderNumber}',
            style: Theme.of(ctx).textTheme.headlineSmall,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Votre demande sera transmise à l’administrateur Sama Sagnsé. L’annulation n’est possible que tant que le tissu n’a pas été préparé.",
                style: TextStyle(
                  fontSize: 12,
                  color: SamaSagnsePalette.taupeGrey,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Raison de votre demande *',
                  hintText: 'Ex: Erreur de métrage, changement de tissu...',
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: SamaSagnsePalette.statusDanger,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Fermer'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SamaSagnsePalette.statusDanger,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      if (reasonCtrl.text.trim().length < 3) {
                        setDialogState(
                          () => errorMsg =
                              'Veuillez préciser la raison (min 3 caractères).',
                        );
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        errorMsg = null;
                      });
                      try {
                        await store.requestOrderCancellation(
                          order.id,
                          reasonCtrl.text.trim(),
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        setDialogState(() {
                          submitting = false;
                          errorMsg = e
                              .toString()
                              .replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(submitting ? 'Envoi...' : 'Envoyer la demande'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openReviewDialog(
    BuildContext context,
    CustomerOrder order,
  ) async {
    int deliveryRating = 5;
    int productRating = 5;
    final commentCtrl = TextEditingController();
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Votre avis — ${order.orderNumber}',
            style: Theme.of(ctx).textTheme.headlineSmall,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Qualité de la livraison',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (int i = 1; i <= 5; i++)
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () =>
                            setDialogState(() => deliveryRating = i),
                        icon: Icon(
                          i <= deliveryRating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: SamaSagnsePalette.satinGold,
                          size: 28,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Qualité du tissu / produit',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (int i = 1; i <= 5; i++)
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () =>
                            setDialogState(() => productRating = i),
                        icon: Icon(
                          i <= productRating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: SamaSagnsePalette.satinGold,
                          size: 28,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: commentCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Commentaire (optionnel)',
                    hintText: 'Délai, emballage, qualité du tissu...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() => submitting = true);
                      await store.submitOrderReview(
                        order.id,
                        deliveryRating: deliveryRating,
                        productRating: productRating,
                        comment: commentCtrl.text,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
              child: Text(submitting ? 'Envoi...' : 'Envoyer mon avis'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (store.currentUser == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 46,
                color: SamaSagnsePalette.satinGold,
              ),
              const SizedBox(height: 12),
              Text(
                'Connectez-vous pour suivre vos commandes',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Retrouvez l’état en temps réel (Validé, En cours d’expédition, Terminé, Annulé).',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RolePortalScreen(
                        store: store,
                        initialRole: UserRole.client,
                        onAuthenticated: (ctx) => Navigator.of(ctx).pop(),
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.login_rounded,
                  color: SamaSagnsePalette.satinGold,
                ),
                label: const Text('Connexion client'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: store.loadMyOrders,
      child: store.myOrders.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 40),
                const Icon(
                  Icons.local_shipping_outlined,
                  size: 48,
                  color: SamaSagnsePalette.satinGold,
                ),
                const SizedBox(height: 12),
                Text(
                  'Aucune commande pour le moment',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Vos commandes apparaîtront ici automatiquement après validation.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: store.myOrders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final order = store.myOrders[index];
                final currentIdx = _pipeline.indexOf(order.status);

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SamaSagnsePalette.pureWhite,
                    borderRadius: BorderRadius.circular(
                      SamaSagnseTheme.cardRadius,
                    ),
                    border: Border.all(color: SamaSagnsePalette.sandBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            order.orderNumber,
                            style: const TextStyle(
                              fontFamily: SamaSagnseTheme.serifFontFamily,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: order.status.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              order.status.labelFr,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: order.status.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${order.deliveryMethod.labelFr} • ${order.paymentMethod.labelFr}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: SamaSagnsePalette.taupeGrey,
                        ),
                      ),
                      if (order.estimatedDeliveryDate != null) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 13,
                              color: SamaSagnsePalette.satinGold,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Livraison prévue : ${formatDateFr(order.estimatedDeliveryDate)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: SamaSagnsePalette.ebony,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 4),
                      if (order.deliveryMethod ==
                              DeliveryMethod.tailorDelivery &&
                          order.tailorWorkshopName != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 4, bottom: 2),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: SamaSagnsePalette.pureLinen,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: SamaSagnsePalette.sandBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Atelier : ${order.tailorWorkshopName}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${order.deliveryZoneName} — ${order.deliveryAddress}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              if (order.tailorPhone != null)
                                Text(
                                  'Tél. tailleur : ${order.tailorPhone}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: SamaSagnsePalette.taupeGrey,
                                  ),
                                ),
                            ],
                          ),
                        )
                      else
                        Text(
                          '${order.deliveryZoneName} — ${order.deliveryAddress}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      if (order.items.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final item in order.items)
                          Text(
                            '• ${item.productName} (${formatQuantity(item.quantity)} ${item.unitLabel})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: SamaSagnsePalette.taupeGrey,
                            ),
                          ),
                      ],
                      if (order.courierName != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Livreur : ${order.courierName} (${order.courierPhone ?? ""})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: SamaSagnsePalette.ebony,
                          ),
                        ),
                      ],
                      if (order.status != OrderStatus.cancelled) ...[
                        const SizedBox(height: 10),
                        for (int i = 0; i < _pipeline.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Icon(
                                  i <= currentIdx
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 16,
                                  color: i <= currentIdx
                                      ? SamaSagnsePalette.statusSuccess
                                      : SamaSagnsePalette.sandBorder,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _pipeline[i].labelFr,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: i == currentIdx
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      const Divider(height: 18),
                      if (order.review != null) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: SamaSagnsePalette.statusSuccess
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: SamaSagnsePalette.statusSuccess
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Merci pour votre avis • Livraison ${order.review!.deliveryRating}/5 ★ • Produit ${order.review!.productRating}/5 ★',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: SamaSagnsePalette.statusSuccess,
                                ),
                              ),
                              if (order.review!.comment != null &&
                                  order.review!.comment!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '« ${order.review!.comment} »',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: SamaSagnsePalette.taupeGrey,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (order.cancellationRequest != null &&
                          order.status != OrderStatus.cancelled) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: (order.cancellationRequest!.status ==
                                        'PENDING'
                                    ? SamaSagnsePalette.statusWarning
                                    : SamaSagnsePalette.taupeGrey)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: (order.cancellationRequest!.status ==
                                          'PENDING'
                                      ? SamaSagnsePalette.statusWarning
                                      : SamaSagnsePalette.sandBorder)
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.cancellationRequest!.status == 'PENDING'
                                    ? "Demande d’annulation en attente de validation admin"
                                    : "Demande d’annulation refusée par la boutique",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: order.cancellationRequest!.status ==
                                          'PENDING'
                                      ? SamaSagnsePalette.statusWarning
                                      : SamaSagnsePalette.taupeGrey,
                                ),
                              ),
                              if (order.cancellationRequest!.reason.isNotEmpty)
                                Text(
                                  'Motif : « ${order.cancellationRequest!.reason} »',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: SamaSagnsePalette.taupeGrey,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            formatFcfa(order.totalFcfa),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (order.status == OrderStatus.validated &&
                              order.cancellationRequest?.status != 'PENDING')
                            TextButton(
                              onPressed: () =>
                                  _openCancelRequestDialog(context, order),
                              child: const Text(
                                "Demander l’annulation",
                                style: TextStyle(
                                  color: SamaSagnsePalette.statusDanger,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          else if (order.status == OrderStatus.prepared ||
                              order.status == OrderStatus.inTransit)
                            const Flexible(
                              child: Text(
                                'Annulation indisponible (préparé)',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: SamaSagnsePalette.taupeGrey,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            )
                          else if (order.status == OrderStatus.completed &&
                              order.review == null)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _openReviewDialog(context, order),
                              icon: const Icon(
                                Icons.star_outline_rounded,
                                size: 17,
                                color: SamaSagnsePalette.satinGold,
                              ),
                              label: const Text(
                                'Donner un avis',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
