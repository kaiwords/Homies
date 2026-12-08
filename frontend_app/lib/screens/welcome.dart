import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../state/app_state.dart';
import '../theme.dart';

// ─── Local palette (welcome screen) ────────────────────────────────────────────
// Brand ink for text/logo, plus the same decorative multi-color set used on
// Home/Finance (theme.dart) so this first screen doesn't read as
// flat monochrome next to the rest of the colorful app.
const _ink = HomiesColors.text; // warm near-black 0xFF1C1A16
const _stone = HomiesColors.textDim; // warm stone 0xFF6B6258
const _faint = HomiesColors.textFaint; // warm muted 0xFFACA49A
const _surface = HomiesColors.surface; // warm white 0xFFFEFDF9
const _surface2 = HomiesColors.surface2; // recessed warm surface
const _border = HomiesColors.border;
const _borderStrong = HomiesColors.borderStrong;

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  // A single controller drives every entrance animation; each block reads a
  // different slice of it (see _FadeSlideIn intervals) to stagger. Runs once.
  late final AnimationController _entrance;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    )..forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final signedIn = state.currentUser != null;

    return Scaffold(
      backgroundColor: HomiesColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FadeSlideIn(
                    parent: _entrance,
                    start: 0.00,
                    end: 0.40,
                    child: const _BrandBar(),
                  ),
                  const SizedBox(height: 22),
                  _FadeSlideIn(
                    parent: _entrance,
                    start: 0.05,
                    end: 0.50,
                    child: _Hero(signedIn: signedIn, state: state),
                  ),
                  if (!signedIn && kDebugMode) ...[
                    const SizedBox(height: 10),
                    _FadeSlideIn(
                      parent: _entrance,
                      start: 0.10,
                      end: 0.55,
                      child: _DemoBanner(onTap: () => context.push('/demo')),
                    ),
                  ],
                  const SizedBox(height: 24),
                  _FadeSlideIn(
                    parent: _entrance,
                    start: 0.15,
                    end: 0.55,
                    child: const _SectionLabel('EVERYTHING IN ONE PLACE'),
                  ),
                  const SizedBox(height: 12),
                  _FeatureGrid(entrance: _entrance),
                  const SizedBox(height: 18),
                  _FadeSlideIn(
                    parent: _entrance,
                    start: 0.55,
                    end: 0.90,
                    child: const _MarketplaceSection(),
                  ),
                  const SizedBox(height: 18),
                  _FadeSlideIn(
                    parent: _entrance,
                    start: 0.62,
                    end: 0.95,
                    child: const _Reassurance(),
                  ),
                  if (!signedIn) ...[
                    const SizedBox(height: 20),
                    _FadeSlideIn(
                      parent: _entrance,
                      start: 0.70,
                      end: 1.00,
                      child: const _AuthCta(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Entrance animation helper ────────────────────────────────────────────────
// Fades + slides its child up as [parent] sweeps through [start]..[end]. Owns its
// CurvedAnimation so it can dispose it (avoids leaking listeners on the parent).
class _FadeSlideIn extends StatefulWidget {
  final Animation<double> parent;
  final double start;
  final double end;
  final Widget child;
  const _FadeSlideIn({
    required this.parent,
    required this.start,
    required this.end,
    required this.child,
  });

  @override
  State<_FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<_FadeSlideIn> {
  late final CurvedAnimation _curved;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _curved = CurvedAnimation(
      parent: widget.parent,
      curve: Interval(widget.start, widget.end, curve: Curves.easeOutCubic),
    );
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(_curved);
  }

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curved,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}

// ─── Press-scale wrapper ──────────────────────────────────────────────────────
// A light tap-to-shrink feedback around any tappable child. Uses a passive
// Listener (it observes pointer events without consuming them, so the button
// inside still receives the tap) plus an implicit AnimatedScale — no controller
// to dispose.
class _PressableScale extends StatefulWidget {
  final Widget child;
  const _PressableScale({required this.child});

  @override
  State<_PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<_PressableScale> {
  double _scale = 1.0;

  void _set(bool down) {
    if (mounted) setState(() => _scale = down ? 0.97 : 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// ─── Brand bar ────────────────────────────────────────────────────────────────

class _BrandBar extends StatelessWidget {
  const _BrandBar();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: HomiesColors.accent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: [
              BoxShadow(
                color: HomiesColors.accent.withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.home_rounded, size: 19, color: Colors.white),
        ),
        const SizedBox(width: 11),
        const Text(
          'homies',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _ink,
            letterSpacing: -0.3,
          ),
        ),
        const Spacer(),
        // Sign in / Create account live at the bottom of the page (_AuthCta) —
        // the brand bar is just the tagline pill for both signed-in and
        // signed-out visitors.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border),
          ),
          child: const Text(
            'Sharehouse, sorted',
            style: TextStyle(
              fontSize: 11.5,
              color: _stone,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Hero ─────────────────────────────────────────────────────────────────────

// Same trick as the marketing site's `.lp-gradient-text` — one word in the
// headline painted with a gradient instead of the flat ink color, so the
// hero on first launch echoes the landing page's signature move.
TextSpan _gradientSpan(String text, TextStyle base) {
  return TextSpan(
    text: text,
    style: base.copyWith(
      foreground: Paint()
        ..shader = const LinearGradient(
          colors: [HomiesColors.purple, HomiesColors.accent, HomiesColors.gold],
        ).createShader(const Rect.fromLTWH(0, 0, 240, 44)),
    ),
  );
}

class _Hero extends StatelessWidget {
  final bool signedIn;
  final HomiesState state;
  const _Hero({required this.signedIn, required this.state});

  @override
  Widget build(BuildContext context) {
    final eyebrow = signedIn ? 'Welcome back' : 'No more spreadsheets';
    const headlineStyle = TextStyle(
      color: _ink,
      fontSize: 36,
      height: 1.08,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.0,
    );
    final subtitle = signedIn
        ? 'Pick up where you left off — bills, chores, and everything your house is keeping track of.'
        : 'Bills, bond, chores, parties and complaints — all in one place, with fair splits and a shared record everyone can trust.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Eyebrow badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: HomiesColors.accentSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            eyebrow,
            style: const TextStyle(
              color: HomiesColors.accentStrong,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text.rich(
          TextSpan(
            style: headlineStyle,
            children: signedIn
                ? [
                    const TextSpan(text: 'Good to see you\nagain, '),
                    _gradientSpan('${state.currentUser!.name}.', headlineStyle),
                  ]
                : [
                    const TextSpan(text: 'Run a sharehouse\nwithout the '),
                    _gradientSpan('drama', headlineStyle),
                    const TextSpan(text: '.'),
                  ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          subtitle,
          style: const TextStyle(color: _stone, fontSize: 15.5, height: 1.5),
        ),
        const SizedBox(height: 26),
        if (signedIn) ...[
          _PressableScale(
            child: _PrimaryButton(
              label: 'Continue as ${state.currentUser!.name}',
              onPressed: () => context.go('/app'),
            ),
          ),
          const SizedBox(height: 12),
          _PressableScale(
            child: _SecondaryButton(
              label: 'Sign out',
              onPressed: () => state.signOut(),
            ),
          ),
        ],
        // Signed-out visitors see the "Create account" / "Sign in" pair at the
        // bottom of the page instead (see _AuthCta) — the hero is just the pitch.
      ],
    );
  }
}

// Solid warm-black CTA with white text.
class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const _PrimaryButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: HomiesColors.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_rounded, size: 19),
          ],
        ),
      ),
    );
  }
}

// Outlined warm-neutral secondary action.
class _SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const _SecondaryButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: _ink,
          backgroundColor: _surface,
          side: const BorderSide(color: _borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      ),
    );
  }
}

// ─── Demo banner (debug only) ─────────────────────────────────────────────────

class _DemoBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _DemoBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderStrong),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: HomiesColors.goldSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.bolt_rounded,
                  color: HomiesColors.gold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Just looking?',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: _ink,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Explore with a demo account — no signup needed.',
                      style: TextStyle(fontSize: 12.5, color: _stone),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: _faint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Marketplace ──────────────────────────────────────────────────────────────

class _MarketplaceSection extends StatelessWidget {
  const _MarketplaceSection();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HomiesColors.purple, HomiesColors.pink],
        ),
        boxShadow: [
          BoxShadow(
            color: HomiesColors.purple.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'MARKETPLACE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(Icons.bed_outlined, size: 20, color: Colors.white),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Got a free room? Find a housemate.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'List an empty room or post what you’re after, message housemates directly, and ask prospective tenants for their track record before they move in.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              _MarketTag(Icons.home_outlined, 'Rooms available'),
              _MarketTag(Icons.search_rounded, 'People looking'),
              _MarketTag(Icons.chat_bubble_outline, 'Message in the post'),
              _MarketTag(Icons.assignment_outlined, 'Performance references'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MarketTag extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MarketTag(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Section label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        color: _faint,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }
}

// ─── Feature grid ─────────────────────────────────────────────────────────────

class _FeatureGrid extends StatelessWidget {
  final Animation<double> entrance;
  const _FeatureGrid({required this.entrance});

  static const _features = [
    _FeatureData(
      Icons.bolt_outlined,
      'Bills & bond',
      'Split utilities, track who paid, prorate by move-in date.',
      HomiesColors.gold,
    ),
    _FeatureData(
      Icons.cleaning_services_outlined,
      'Chores',
      'A fair roster with photo proof and a paper trail.',
      HomiesColors.teal,
    ),
    _FeatureData(
      Icons.celebration_outlined,
      'Parties & rules',
      'Plan events, RSVP, and keep house rules clear.',
      HomiesColors.purple,
    ),
    _FeatureData(
      Icons.door_back_door_outlined,
      'Move out clean',
      '2-week notice, bond release, deductions explained.',
      HomiesColors.pink,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 12.0;
        final cols = c.maxWidth < 380 ? 1 : 2;
        final tileW = (c.maxWidth - (cols - 1) * gap) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < _features.length; i++)
              SizedBox(
                width: tileW,
                // Each card fades/slides in on its own stagger, so the section
                // reads as one card at a time rather than the whole grid
                // arriving as a single block.
                child: _FadeSlideIn(
                  parent: entrance,
                  start: 0.18 + i * 0.09,
                  end: 0.55 + i * 0.09,
                  child: _FeatureCard(_features[i]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FeatureData {
  final IconData icon;
  final String title;
  final String body;
  final Color color;
  const _FeatureData(this.icon, this.title, this.body, this.color);
}

class _FeatureCard extends StatelessWidget {
  final _FeatureData data;
  const _FeatureCard(this.data);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        border: Border(
          left: BorderSide(color: _border),
          right: BorderSide(color: _border),
          bottom: BorderSide(color: _border),
          top: BorderSide(color: data.color, width: 3),
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(data.icon, size: 20, color: data.color),
          ),
          const SizedBox(height: 12),
          Text(
            data.title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: _ink,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            data.body,
            style: const TextStyle(color: _stone, fontSize: 12.5, height: 1.4),
          ),
        ],
      ),
    );
  }
}

// ─── Auth CTA (signed-out only, bottom of page) ────────────────────────────────

class _AuthCta extends StatelessWidget {
  const _AuthCta();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _PressableScale(
          child: _PrimaryButton(
            label: 'Create account',
            onPressed: () => context.push('/signup'),
          ),
        ),
        const SizedBox(height: 12),
        _PressableScale(
          child: _SecondaryButton(
            label: 'Sign in',
            onPressed: () => context.push('/login'),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Free to set up · takes about a minute',
          style: TextStyle(
            color: _faint,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ─── Reassurance ──────────────────────────────────────────────────────────────

class _Reassurance extends StatelessWidget {
  const _Reassurance();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: HomiesColors.tealSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.verified_user_rounded,
              color: HomiesColors.teal,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Transparent splits and a shared record everyone can trust — so the house stays drama-free.',
              style: TextStyle(fontSize: 12.5, color: _stone, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
