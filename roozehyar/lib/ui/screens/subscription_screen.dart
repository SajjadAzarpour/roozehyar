/// Subscription destination, also used as the expired-access wall.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../domain/subscription/subscription_access.dart';
import '../../domain/subscription/subscription_plan.dart';
import '../motion.dart';
import '../widgets/common.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    super.key,
    required this.access,
    this.locked = false,
  });

  final SubscriptionAccess access;
  final bool locked;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  SubscriptionPlan _selected = SubscriptionPlan.monthly;

  Future<void> _buySelected() async {
    await widget.access.buy(_selected);
    _showOperationResult();
  }

  Future<void> _restorePurchases() async {
    await widget.access.restorePurchases();
    _showOperationResult();
  }

  void _showOperationResult() {
    if (!mounted) return;
    final message = widget.access.error ?? widget.access.operationOutcome;
    if (message == null) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.access,
    builder: (context, _) {
      final access = widget.access;
      return PopScope(
        canPop: !widget.locked,
        child: Scaffold(
          key: const ValueKey('subscription-screen'),
          appBar: AppBar(
            toolbarHeight: 68,
            automaticallyImplyLeading: false,
            leading: widget.locked
                ? const Icon(Icons.lock_outline_rounded)
                : Navigator.of(context).canPop()
                ? IconButton(
                    key: const ValueKey('subscription-back'),
                    tooltip: 'بازگشت',
                    onPressed: () {
                      Motion.dismiss();
                      Navigator.maybePop(context);
                    },
                    icon: const Icon(Icons.arrow_back_rounded),
                  )
                : null,
            title: const Text('اشتراک فستینو'),
            centerTitle: true,
          ),
          bottomNavigationBar: access.configured
              ? _purchaseBar(context, access)
              : null,
          body: ConceptBackdrop(
            sceneAsset: 'page_scene_wellbeing',
            decorationAsset: 'page_decor_wellbeing',
            child: SafeArea(
              top: false,
              child: ListView(
                key: const ValueKey('subscription-list'),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  const FadeSlideIn(child: _SubscriptionHero()),
                  const SizedBox(height: 16),
                  _AccessStatus(access: access),
                  const SizedBox(height: 24),
                  const Text(
                    'ریتم مناسب خودت را انتخاب کن',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'همه پلن‌ها تمام امکانات برنامه را دارند؛ فقط مدت همراهی متفاوت است.',
                    style: TextStyle(
                      color: AppTheme.secondaryText(context),
                      height: 1.8,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final plan in SubscriptionPlan.values) ...[
                    FadeSlideIn(
                      index: plan.index + 1,
                      child: _PlanCard(
                        plan: plan,
                        selected: _selected == plan,
                        active: access.activePlan == plan,
                        marketPrice: access.productPrices[plan],
                        onTap: access.isBusy
                            ? null
                            : () {
                                Motion.selection();
                                setState(() => _selected = plan);
                              },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 6),
                  const _SharedBenefits(),
                  const SizedBox(height: 16),
                  _checkout(context, access),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _purchaseBar(BuildContext context, SubscriptionAccess access) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(color: scheme.outline.withValues(alpha: 0.18)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: FilledButton(
            key: const ValueKey('subscription-buy-bottom'),
            onPressed: access.isBusy ? null : _buySelected,
            child: access.isBusy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text('ادامه با پلن ${_selected.titleFa} در بازار'),
          ),
        ),
      ),
    );
  }

  Widget _checkout(BuildContext context, SubscriptionAccess access) {
    final enabled = access.configured && !access.isBusy;
    final price = access.productPrices[_selected];
    final tone = Theme.of(context).colorScheme;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'انتخاب تو: ${_selected.titleFa} · ${_period(_selected)}',
            key: const ValueKey('subscription-selected-summary'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            price ?? '${_price(_selected.priceToman)} تومان',
            style: TextStyle(
              color: tone.primary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (price == null) ...[
            const SizedBox(height: 4),
            Text(
              'قیمت پیشنهادی؛ مبلغ نهایی در کافه‌بازار نمایش داده می‌شود.',
              style: TextStyle(
                fontSize: 12,
                height: 1.7,
                color: AppTheme.secondaryText(context),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!access.configured) ...[
            _Notice(
              icon: Icons.construction_rounded,
              text: 'پرداخت بازار هنوز پیکربندی نشده است.',
              color: tone.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
          ],
          if (access.error != null) ...[
            _Notice(
              key: const ValueKey('subscription-error'),
              icon: Icons.info_outline_rounded,
              text: access.error!,
              color: tone.error,
            ),
            const SizedBox(height: 12),
          ],
          if (access.operationOutcome != null) ...[
            _Notice(
              key: const ValueKey('subscription-operation-outcome'),
              icon: Icons.check_circle_outline_rounded,
              text: access.operationOutcome!,
              color: tone.primary,
            ),
            const SizedBox(height: 12),
          ],
          FilledButton(
            key: const ValueKey('subscription-buy'),
            onPressed: enabled ? _buySelected : null,
            child: access.isBusy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('ادامه و خرید در کافه‌بازار'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('subscription-restore'),
            onPressed: enabled ? _restorePurchases : null,
            icon: const Icon(Icons.restore_rounded, size: 19),
            label: const Text('بازیابی خریدهای قبلی'),
          ),
          const SizedBox(height: 12),
          Text(
            'پیش از تأیید، مبلغ و شرایط خرید را در کافه‌بازار بررسی کن. هر زمان می‌توانی برای خرید یا تغییر پلن به این صفحه برگردی.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.secondaryText(context),
              fontSize: 12,
              height: 1.8,
            ),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionHero extends StatelessWidget {
  const _SubscriptionHero();

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFF174F40), Color(0xFF092F28)],
      ),
      border: Border.all(color: AppTheme.goldLight.withValues(alpha: 0.55)),
      boxShadow: [
        BoxShadow(
          color: AppTheme.emeraldDark.withValues(alpha: 0.13),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 2.1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const AppImage(
                'persian_wellbeing_tea_v1',
                fit: BoxFit.cover,
                alignment: Alignment(0, -0.15),
                cacheWidth: 1200,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x22092F28), Color(0x88092F28)],
                  ),
                ),
              ),
              PositionedDirectional(
                top: 14,
                start: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xD9092F28),
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(
                      color: AppTheme.goldLight.withValues(alpha: 0.7),
                    ),
                  ),
                  child: const Icon(
                    Icons.workspace_premium_outlined,
                    color: AppTheme.goldLight,
                    size: 25,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 8, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'برای روزهای بهتر،\nهمراهت می‌مانیم',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'غذای خوب، ریتم آرام و یک مسیر شخصی',
                style: TextStyle(
                  color: Color(0xFFEEE8CB),
                  fontSize: 13,
                  height: 1.8,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AccessStatus extends StatelessWidget {
  const _AccessStatus({required this.access});
  final SubscriptionAccess access;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = access.isTrial
        ? '۳۰ روز مهمان فستینو هستی'
        : access.canAccess
        ? 'اشتراک تو فعال است'
        : 'برای ادامه، اشتراک تهیه کن';
    final description = access.isTrial
        ? '${_remaining(access.trialRemaining)} از فرصت رایگان باقی مانده است. این فرصت از اولین اجرای برنامه شروع می‌شود.'
        : access.canAccess
        ? '${access.activePlan?.titleFa ?? 'پلن فعال'}${access.expiresAt == null ? '' : ' · تا ${_date(access.expiresAt!)}'}'
        : access.statusMessage;
    return SoftCard(
      key: const ValueKey('subscription-access-status'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            access.isTrial
                ? Icons.hourglass_top_rounded
                : access.canAccess
                ? Icons.verified_outlined
                : Icons.lock_outline_rounded,
            color: scheme.primary,
            size: 28,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.secondaryText(context),
              fontSize: 13,
              height: 1.8,
            ),
          ),
          if (access.isTrial) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value:
                    (access.trialRemaining.inSeconds /
                            SubscriptionAccess.trialDuration.inSeconds)
                        .clamp(0, 1),
                minHeight: 5,
                color: scheme.primary,
                backgroundColor: scheme.primary.withValues(alpha: 0.12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.active,
    required this.onTap,
    this.marketPrice,
  });

  final SubscriptionPlan plan;
  final bool selected;
  final bool active;
  final String? marketPrice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final accent = switch (plan) {
      SubscriptionPlan.monthly =>
        dark ? const Color(0xFFB2DDCE) : AppTheme.teal,
      SubscriptionPlan.quarterly =>
        dark ? const Color(0xFFAFC9EF) : AppTheme.cobalt,
      SubscriptionPlan.halfYear =>
        dark ? const Color(0xFFDFBDDD) : const Color(0xFF8E587E),
      SubscriptionPlan.yearly => dark ? AppTheme.goldLight : AppTheme.gold,
    };
    final icon = switch (plan) {
      SubscriptionPlan.monthly => Icons.eco_outlined,
      SubscriptionPlan.quarterly => Icons.spa_outlined,
      SubscriptionPlan.halfYear => Icons.park_outlined,
      SubscriptionPlan.yearly => Icons.workspace_premium_outlined,
    };
    final savings = (100 * (1 - plan.priceToman / (149000 * plan.months)))
        .round();
    return Semantics(
      selected: selected,
      button: true,
      label: '${plan.titleFa}، ${_period(plan)}',
      child: AnimatedContainer(
        duration: Motion.reduced(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected
              ? (dark ? const Color(0xFF20362E) : const Color(0xFFF0F6EE))
              : scheme.surface,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(
            color: selected ? scheme.primary : accent.withValues(alpha: 0.25),
            width: selected ? 1.8 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                  ),
                ]
              : [],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(23),
          child: InkWell(
            key: ValueKey('subscription-plan-${plan.name}'),
            borderRadius: BorderRadius.circular(23),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(icon, color: accent, size: 25),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plan.titleFa,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              _period(plan),
                              style: TextStyle(
                                color: AppTheme.secondaryText(context),
                                fontSize: 12,
                                height: 1.7,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: selected ? scheme.primary : scheme.outline,
                        size: 24,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        marketPrice ?? '${_price(plan.priceToman)} تومان',
                        style: TextStyle(
                          fontSize: 23,
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (marketPrice == null)
                        Text(
                          'پیشنهادی',
                          style: TextStyle(
                            color: AppTheme.secondaryText(context),
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                  if (plan.months > 1 && marketPrice == null) ...[
                    const SizedBox(height: 3),
                    Text(
                      'ماهی ${_price((plan.priceToman / plan.months).round())} تومان',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.7,
                        color: AppTheme.secondaryText(context),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      if (active)
                        _Tag(text: 'پلن فعلی تو', color: scheme.primary),
                      if (plan == SubscriptionPlan.quarterly)
                        _Tag(text: 'پیشنهاد ما', color: accent),
                      if (plan == SubscriptionPlan.yearly)
                        _Tag(text: 'یک سال همراهی', color: accent),
                      if (savings > 0 && marketPrice == null)
                        _Tag(
                          text: '${Fmt.num('$savings')}٪ به‌صرفه‌تر از ماهانه',
                          color: accent,
                        ),
                      if (plan == SubscriptionPlan.monthly)
                        _Tag(text: 'شروع یک عادت تازه', color: accent),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SharedBenefits extends StatelessWidget {
  const _SharedBenefits();

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'در تمام پلن‌ها همراه توست',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        for (final benefit in const [
          (Icons.timer_outlined, 'فست، رمضان و یادآورها'),
          (Icons.restaurant_menu_rounded, 'غذاها، مواد اولیه و دستور پخت'),
          (Icons.camera_alt_outlined, 'ثبت غذا با عکس و بارکد'),
          (Icons.insights_rounded, 'گزارش‌ها و هدف‌های شخصی'),
          (Icons.music_note_outlined, 'موسیقی و صداهای آرام'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  benefit.$1,
                  size: 21,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    benefit.$2,
                    style: const TextStyle(fontSize: 13, height: 1.6),
                  ),
                ),
              ],
            ),
          ),
        const Divider(),
        Text(
          'اطلاعاتت روی دستگاه می‌ماند؛ برای خرید و بازیابی، اتصال به کافه‌بازار لازم است.',
          style: TextStyle(
            color: AppTheme.secondaryText(context),
            fontSize: 12,
            height: 1.8,
          ),
        ),
      ],
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11, height: 1.5, color: color),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({
    super.key,
    required this.icon,
    required this.text,
    required this.color,
  });
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 12, height: 1.8),
          ),
        ),
      ],
    ),
  );
}

/// First item in Settings, with the same live access status as the paywall.
class SubscriptionSettingsCard extends StatelessWidget {
  const SubscriptionSettingsCard({super.key, required this.access});
  final SubscriptionAccess access;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: access,
    builder: (context, _) => Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF164E40), Color(0xFF0A352C)],
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.goldLight.withValues(alpha: 0.7)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          key: const ValueKey('settings-subscription-entry'),
          borderRadius: BorderRadius.circular(22),
          onTap: () => pushScoped(context, SubscriptionScreen(access: access)),
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 3),
                  child: Icon(
                    Icons.workspace_premium_outlined,
                    color: AppTheme.goldLight,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        access.activePlan == null
                            ? 'فعال‌سازی اشتراک'
                            : 'اشتراک و ارتقای پلن',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        access.isTrial
                            ? '${_remaining(access.trialRemaining)} فرصت رایگان باقی مانده'
                            : access.activePlan == null
                            ? 'انتخاب از چهار پلن، از یک ماه تا یک سال'
                            : 'پلن ${access.activePlan!.titleFa} فعال است · مشاهده پلن‌ها',
                        style: const TextStyle(
                          color: Color(0xFFEAE6D6),
                          fontSize: 12,
                          height: 1.8,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Padding(
                  padding: EdgeInsets.only(top: 7),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    color: AppTheme.goldLight,
                    size: 21,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

String _price(int amount) => Fmt.num(
  '$amount'.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]}٬',
  ),
);

String _period(SubscriptionPlan plan) =>
    '${Fmt.num('${plan.months}')} ماه دسترسی کامل';

String _remaining(Duration duration) {
  if (duration.inSeconds < 60) return 'کمتر از یک دقیقه';
  final totalMinutes = (duration.inMilliseconds / 60000).ceil();
  final days = totalMinutes ~/ (24 * 60);
  final hours = (totalMinutes % (24 * 60)) ~/ 60;
  final minutes = totalMinutes % 60;
  return [
    if (days > 0) '${Fmt.num('$days')} روز',
    if (hours > 0) '${Fmt.num('$hours')} ساعت',
    if (minutes > 0) '${Fmt.num('$minutes')} دقیقه',
  ].join(' و ');
}

String _date(DateTime utc) {
  final date = JalaliDate.fromGregorian(utc.toLocal());
  return '${Fmt.num('${date.day}')} ${date.monthName} ${Fmt.num('${date.year}')}';
}
